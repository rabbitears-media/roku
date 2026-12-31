sub testRuntimeLeadsWithHours()
    assertEqual(formatRuntime(166), "2h 46m")
    assertEqual(formatRuntime(120), "2h")
    assertEqual(formatRuntime(50), "50m")
    assertEqual(formatRuntime(invalid), "")
end sub

sub testDurationToTheNearestMinute()
    assertEqual(formatDuration(166 * 60000 + 20000), "2h 46m")
    assertEqual(formatDuration(49 * 60000 + 30000), "50m")
    assertEqual(formatDuration(0), "")
    assertEqual(formatDuration(invalid), "")
end sub

sub testPartsSkipTheEmptyOnes()
    assertEqual(formatParts(["2024", "", "2h 46m"]), "2024 · 2h 46m")
    assertEqual(formatParts(["", ""]), "")
    assertEqual(formatParts([]), "")
end sub

sub testTimeLeft()
    assertEqual(formatLeft(50, 27 * 60000), "23m left")
    assertEqual(formatLeft(166, 60000), "2h 45m left")
    assertEqual(formatLeft(invalid, 1000), "")
end sub

sub testClock()
    assertEqual(formatClock(1504), "25:04")
    assertEqual(formatClock(3723), "1:02:03")
    assertEqual(formatClock(-5), "0:00")
end sub

sub testMbpsDropsTrailingZero()
    assertEqual(formatMbps(38000000), "38 Mb/s")
    assertEqual(formatMbps(8000000), "8 Mb/s")
    assertEqual(formatMbps(1500000), "1.5 Mb/s")
    assertEqual(formatMbps(800000), "0.8 Mb/s")
end sub

sub testResolutionLabel()
    assertEqual(formatResolution(3840, 2160), "4K")
    assertEqual(formatResolution(1920, 800), "1080p")
    assertEqual(formatResolution(1280, 720), "720p")
    assertEqual(formatResolution(854, 480), "480p")
    assertEqual(formatResolution(640, 360), "360p")
    assertEqual(formatResolution(1920, 804), "1080p", "a scope picture is as wide as 1080p")
    assertEqual(formatResolution(1600, 668), "1080p", "the server's bands: 1080p from 1600 wide")
    assertEqual(formatResolution(1200, 500), "720p", "720p from 1200 wide")
end sub

sub testItemTitleAndEpisodeCode()
    e = { kind: "episode", parsedTitle: "woes.hollow", seasonNumber: 2, episodeNumber: 4, metadata: { title: "Woe's Hollow" } }
    assertEqual(itemTitle(e), "Woe's Hollow")
    assertEqual(itemTitle({ parsedTitle: "Flow" }), "Flow")
    assertEqual(formatEpisodeCode(e), "S2 E4")
    assertEqual(formatEpisodeLine(e), "S2 E4 · Woe's Hollow")
    assertEqual(formatEpisodeLine({ kind: "episode", parsedTitle: "S01E05", seasonNumber: 1, episodeNumber: 5 }), "S1 E5", "the parsed title is only the code")
    assertEqual(formatEpisodeLine({ kind: "episode", parsedTitle: "S01E05", seasonNumber: 1, episodeNumber: 5, metadata: { title: "" } }), "S1 E5")
end sub

sub testYear()
    assertEqual(formatYear({ metadata: { releaseDate: "2024-03-01" } }), "2024")
    assertEqual(formatYear({ parsedYear: 1995 }), "1995")
    assertEqual(formatYear({}), "")
    assertEqual(formatYear({ parsedYear: 2019, metadata: { releaseDate: "2018-12-25" } }), "2019", "the parsed year, as on Apple")
end sub


sub testDate()
    assertEqual(formatDate("2025-02-07"), "Feb 7, 2025")
    assertEqual(formatDate("2024-12-25T00:00:00Z"), "Dec 25, 2024")
    assertEqual(formatDate(invalid), "")
    assertEqual(formatDate("2024-00-10"), "", "a month outside 01-12")
    assertEqual(formatDate("2024-13-10"), "", "a month outside 01-12")
end sub

sub testLanguage()
    assertEqual(formatLanguage("eng"), "English")
    assertEqual(formatLanguage("spa"), "Spanish")
    assertEqual(formatLanguage(invalid), "Unknown")
    assertEqual([formatLanguage(""), formatLanguage("UND"), formatLanguage("und-US")], ["Unknown", "Unknown", "Unknown"])
end sub

sub testALanguageIsNamedByAnyIsoCodeAsTheOtherClientsNameIt()
    assertEqual([formatLanguage("tur"), formatLanguage("heb"), formatLanguage("tha"), formatLanguage("xho")], ["Turkish", "Hebrew", "Thai", "Xhosa"])
    assertEqual([formatLanguage("cze"), formatLanguage("ces"), formatLanguage("cs")], ["Czech", "Czech", "Czech"], "B, T and two-letter codes alike")
    assertEqual([formatLanguage("en"), formatLanguage("EN"), formatLanguage("pt-BR"), formatLanguage("zh_Hant")], ["English", "English", "Portuguese", "Chinese"], "case and region dropped, as web")
    assertEqual([formatLanguage("gre"), formatLanguage("nob"), formatLanguage("gla")], ["Greek", "Norwegian Bokmål", "Scottish Gaelic"], "the common name, not ISO's long one")
    assertEqual([formatLanguage("xyz"), formatLanguage("xx-YY")], ["XYZ", "XX"], "a code no table names shows as itself, as web")
end sub

sub testAudioTrackIsItsLanguageAndChannels()
    assertEqual(formatAudio({ language: "eng", title: "Dolby Atmos 7.1", codec: "truehd", channels: 8 }), "English · 7.1", "never the title")
    assertEqual(formatAudio({ language: "eng", codec: "eac3", channels: 6 }), "English · 5.1", "never the codec beside channels")
    assertEqual(formatAudio({ language: "fre", codec: "aac", channels: 2 }), "French · Stereo")
    assertEqual(formatAudio({ language: "ger", codec: "aac", channels: 1 }), "German · Mono")
    assertEqual(formatAudio({ language: "jpn", codec: "dts", channels: 3 }), "Japanese · 3 ch", "a count with no name")
    assertEqual(formatAudio({ language: "und", codec: "aac", channels: 2 }), "Stereo", "no language shows the sound type alone")
    assertEqual(formatAudio({ codec: "eac3", channels: 6 }), "5.1")
    assertEqual(formatAudio({ language: "", title: "Commentary", codec: "aac", channels: 2 }), "Stereo")
    assertEqual(formatAudio({ language: "spa", codec: "eac3" }), "Spanish · EAC3", "no channels: the codec")
end sub

sub testSubtitleTrackIsItsLanguageAndTitle()
    assertEqual(formatSubtitle({ language: "eng", title: "English SDH" }), "English SDH", "a title naming the language stands alone")
    assertEqual(formatSubtitle({ language: "eng", title: "english (CC)" }), "english (CC)", "in any case")
    assertEqual(formatSubtitle({ language: "eng", title: "SDH" }), "English SDH")
    assertEqual(formatSubtitle({ language: "spa", title: "Signs" }), "Spanish Signs")
    assertEqual(formatSubtitle({ language: "spa" }), "Spanish")
    assertEqual(formatSubtitle({ language: "spa", title: "" }), "Spanish")
    assertEqual(formatSubtitle({ language: "fre", forced: true }), "French (forced)")
    assertEqual(formatSubtitle({ language: "fre", title: "Signs", forced: true }), "French Signs (forced)")
end sub

function subs(specs as object) as object
    tracks = [{ kind: "audio", language: "fre" }]
    for each s in specs
        parts = s.Split("/")
        t = { kind: "subtitle", language: parts[0] }
        if parts.Count() > 1 then t.title = parts[1]
        tracks.Push(t)
    end for
    return tracks
end function

sub testSubtitlesLineListsAFewAndSummarizesMany()
    assertEqual(formatSubtitles(subs(["eng"])), "English")
    assertEqual(formatSubtitles(subs(["eng", "eng/SDH", "spa"])), "English, English SDH, Spanish")
    assertEqual(formatSubtitles(subs(["eng", "eng/SDH", "spa", "fre", "ger"])), "English, English SDH, +3 other languages")
    assertEqual(formatSubtitles(subs(["eng", "spa", "spa/SDH", "spa"])), "English, +1 other language")
    assertEqual(formatSubtitles(subs(["eng", "eng", "eng", "eng"])), "English")
    assertEqual(formatSubtitles(subs(["spa", "fre", "ger", "ita"])), "4 languages")
    assertEqual(formatSubtitles(subs(["spa", "spa/SDH", "spa", "spa"])), "Spanish, Spanish SDH")
    assertEqual(formatSubtitles(subs(["EN-us", "en", "spa", "fre"])), "English, +2 other languages", "en and a region count as English, named once")
    assertEqual(formatSubtitles(subs(["eng", "und", "", "spa"])), "English, +2 other languages", "missing and und are one language")
    assertEqual(formatSubtitles(subs([])), "")
end sub

sub testVideoLine()
    file = { bitrate: 38000000, tracks: [{ kind: "video", codec: "hevc", width: 3840, height: 2160, hdrFormat: "hdr10" }] }
    assertEqual(formatVideo(file), "4K HDR10 · HEVC · 38 Mb/s")
    file.tracks[0].hdrFormat = "dolby_vision"
    assertEqual(formatVideo(file), "4K Dolby Vision · HEVC · 38 Mb/s")
    assertEqual(formatVideo({ tracks: [{ kind: "video", codec: "h264", width: 1920, height: 1080 }] }), "1080p · H.264")
    assertEqual(formatVideo(invalid), "")
end sub

sub testVideoLineReadsAnUnknownHdrFormatAndAnUnsizedTrack()
    file = { tracks: [{ kind: "video", codec: "hevc", width: 3840, height: 2160, hdrFormat: "hdr_vivid" }] }
    assertEqual(formatVideo(file), "4K HDR · HEVC", "an HDR format this build does not name")
    assertEqual(formatFormatLine(file)[1], { icon: "lucide-sun.png", text: "HDR" })
    assertEqual(formatVideo({ tracks: [{ kind: "video", codec: "h264" }] }), "H.264", "no width or height")
    assertEqual(formatVideo({ tracks: [{ kind: "video", codec: "h264", hdrFormat: "hlg" }] }), "HLG · H.264")
end sub

sub testCountsGroupThousands()
    assertEqual(formatCount(1210), "1,210")
    assertEqual(formatCount(14), "14")
    assertEqual(formatCount(1000000), "1,000,000")
    assertEqual(formatCountOf(1, "song"), "1 song")
    assertEqual(formatCountOf(1140, "movie"), "1,140 movies")
    assertEqual(formatCountOf(0, "video"), "0 videos")
    assertEqual(formatCountOf(2000, "song", true), "2,000+ songs", "rows remain to load")
end sub

sub testAPagedListCountsFromTheServersTotal()
    assertEqual(formatCountOfTotal(3150, 2000, "song", true), "3,150 songs", "rows remain to load")
    assertEqual(formatCountOfTotal(1, 1, "album", false), "1 album")
    assertEqual(formatCountOfTotal(0, 0, "station", false), "0 stations")
    assertEqual(formatCountOfTotal(invalid, 2000, "video", true), "2,000+ videos", "no total to go by")
    assertEqual(formatCountOfTotal(invalid, 7, "video", false), "7 videos")
end sub

sub testAFilteredCountSaysHowManyOfAll()
    assertEqual(formatCountOfAll(38, 412, "movie", false), "38 of 412 movies")
    assertEqual(formatCountOfAll(1, 1, "album", false), "1 of 1 album")
    assertEqual(formatCountOfAll(0, 1210, "song", false), "0 of 1,210 songs")
    assertEqual(formatCountOfAll(2000, 4100, "video", true), "2,000+ of 4,100 videos", "rows remain to load")
end sub

sub testDaysAgoAsTheBoardsWordThem()
    today = "2026-11-14"
    assertEqual(formatAgo("2026-11-14", today), "today")
    assertEqual(formatAgo("2026-11-13", today), "yesterday")
    assertEqual(formatAgo("2026-11-11", today), "3 days ago")
    assertEqual(formatAgo("2026-11-05", today), "last week")
    assertEqual(formatAgo("2026-10-31", today), "2 weeks ago")
    assertEqual(formatAgo("2026-10-10", today), "last month")
    assertEqual(formatAgo("2026-09-01", today), "2 months ago")
    assertEqual(formatAgo("2025-10-01", today), "last year")
    assertEqual(formatAgo("2023-02-28", today), "3 years ago")
    assertEqual(formatAgo("2024-03-01", "2024-02-28"), "today", "a date after today reads today")
    assertEqual(formatAgo("2024-03-01", "2024-03-02"), "yesterday", "across a leap day")
    assertEqual(formatAgo(invalid, today), "")
end sub

sub testAgoBoundariesOfTheStandard()
    today = "2026-11-14"
    assertEqual(formatAgo("2026-11-08", today), "6 days ago")
    assertEqual(formatAgo("2026-11-07", today), "last week", "7 days")
    assertEqual(formatAgo("2026-11-01", today), "last week", "13 days")
    assertEqual(formatAgo("2026-10-31", today), "2 weeks ago", "14 days")
    assertEqual(formatAgo("2026-10-16", today), "4 weeks ago", "29 days")
    assertEqual(formatAgo("2026-10-15", today), "last month", "30 days")
    assertEqual(formatAgo("2026-09-16", today), "last month", "59 days")
    assertEqual(formatAgo("2026-09-15", today), "2 months ago", "60 days")
    assertEqual(formatAgo("2025-11-15", today), "12 months ago", "364 days")
    assertEqual(formatAgo("2025-11-14", today), "last year", "365 days")
    assertEqual(formatAgo("2024-11-15", today), "last year", "729 days")
    assertEqual(formatAgo("2024-11-14", today), "2 years ago", "730 days")
end sub

sub testLengthShowsOnlyTheUnitsItHasAndOmitsZeros()
    assertEqual(formatLength(114 * 60000), "1h 54m")
    assertEqual(formatLength(120 * 60000), "2h", "no 0m")
    assertEqual(formatLength(28 * 60000 + 12000), "28m 12s")
    assertEqual(formatLength(45000), "45s")
    assertEqual(formatLength(3600000 + 5000), "1h 5s", "a zero minute is omitted between")
    assertEqual(formatLength(28 * 60000 + 12400), "28m 12s", "to the nearest second")
    assertEqual(formatLength(0), "")
    assertEqual(formatLength(invalid), "")
end sub

sub testMovieSublineIsRuntimeThenYear()
    assertEqual(formatMovie({ parsedYear: 2024, metadata: { runtimeMinutes: 114 } }), "1h 54m · 2024")
    assertEqual(formatMovie({ metadata: { runtimeMinutes: 120, releaseDate: "1999-03-31" } }), "2h · 1999")
    assertEqual(formatMovie({ parsedYear: 1999 }), "1999", "no runtime: no dangling separator")
    assertEqual(formatMovie({ metadata: { runtimeMinutes: 90 } }), "1h 30m", "no year")
    assertEqual(formatMovie({ metadata: { runtimeMinutes: 0 } }), "", "zero runtime")
    assertEqual(formatMovie({}), "")
end sub

sub testShowSublineIsRuntimeThenSeasonsWithNoYear()
    show = { parsedYear: 2019, metadata: { runtimeMinutes: 58 } }
    assertEqual(formatShow(show, 4), "58m · 4 seasons")
    assertEqual(formatShow(show, 1), "58m · 1 season")
    assertEqual(formatShow(show, 0), "58m", "never 0 seasons")
    assertEqual(formatShow(show, invalid), "58m")
    assertEqual(formatShow({ parsedYear: 2019 }, 3), "3 seasons", "no runtime")
    assertEqual(formatShow({}, invalid), "")
end sub

sub testSeasonSublineIsRuntimeEpisodesThenItsYear()
    season = { metadata: { runtimeMinutes: 45, releaseDate: "2019-09-01" } }
    assertEqual(formatSeason(season, 10, invalid), "45m · 10 episodes · 2019")
    assertEqual(formatSeason(season, 1, invalid), "45m · 1 episode · 2019")
    assertEqual(formatSeason({ parsedYear: 2020 }, 8, invalid), "8 episodes · 2020", "no runtime")
    first = { metadata: { releaseDate: "2018-12-30" } }
    assertEqual(formatSeason({ metadata: { runtimeMinutes: 45 } }, 8, first), "45m · 8 episodes · 2018", "the first episode's year")
    assertEqual(formatSeason(season, 0, invalid), "45m · 2019", "never 0 episodes")
    assertEqual(formatSeason(season, invalid, invalid), "45m · 2019")
    assertEqual(formatSeason({}, 5, invalid), "5 episodes", "no year anywhere")
end sub

sub testEpisodeInContextIsRuntimeThenTheAirDate()
    e = { metadata: { runtimeMinutes: 28, releaseDate: "1999-10-31" } }
    assertEqual(formatEpisodeIn(e), "28m · Oct 31, 1999")
    assertEqual(formatEpisodeIn({ metadata: { runtimeMinutes: 28, releaseDate: "1999-10-01" } }), "28m · Oct 1, 1999", "the day is not padded")
    assertEqual(formatEpisodeIn({ metadata: { releaseDate: "1999-10-31" } }), "Oct 31, 1999", "no runtime")
    assertEqual(formatEpisodeIn({ metadata: { runtimeMinutes: 28 } }), "28m", "no air date")
    assertEqual(formatEpisodeIn(e, "11m left"), "28m · Oct 31, 1999 · 11m left", "the marker comes last")
    assertEqual(formatEpisodeIn({}, "11m left"), "11m left")
end sub

sub testEpisodeOutOfContextIsRuntimeThenTheShowWithNoDate()
    e = { metadata: { runtimeMinutes: 28, releaseDate: "1999-10-31" } }
    assertEqual(formatEpisodeOut(e, "Harbor Lights"), "28m · Harbor Lights")
    assertEqual(formatEpisodeOut(e, invalid), "28m", "no show name")
    assertEqual(formatEpisodeOut({}, "Harbor Lights"), "Harbor Lights", "no runtime")
    assertEqual(formatEpisodeOut(e, "Harbor Lights", "11m left"), "28m · Harbor Lights · 11m left")
    assertEqual(formatEpisodeOut({}, invalid), "")
    withShow = { metadata: { runtimeMinutes: 28 }, showId: 7, showTitle: "Silicon Valley" }
    assertEqual(formatEpisodeOut(withShow, invalid), "28m · Silicon Valley", "the item's own showTitle when no name is given")
    assertEqual(formatEpisodeOut(withShow, "Harbor Lights"), "28m · Harbor Lights", "a given name wins")
end sub

sub testVideoSublineIsLengthThenAgoThenChannel()
    v = { channelTitle: "ThePrimeagen", durationMs: 18 * 60000, publishedOn: "2026-11-13" }
    assertEqual(formatVideoSubline(v, "2026-11-14", true), "18m · yesterday · ThePrimeagen")
    assertEqual(formatVideoSubline(v, "2026-11-14", false), "18m · yesterday", "on the channel's own page")
    v.durationMs = 42 * 60000 + 59000
    assertEqual(formatVideoSubline(v, "2026-11-14", false), "42m 59s · yesterday", "seconds as known")
    assertEqual(formatVideoSubline({ channelTitle: "Pocket Atlas" }, "2026-11-14", true), "Pocket Atlas", "only the channel")
    assertEqual(formatVideoSubline({ durationMs: 0, publishedOn: "2026-11-14", channelTitle: "C" }, "2026-11-14", true), "today · C", "zero length")
    assertEqual(formatVideoSubline({ durationMs: 45000 }, "2026-11-14", true), "45s", "no date, no channel")
    assertEqual(formatVideoSubline({}, "2026-11-14", false), "")
end sub

sub testProfileColorIsTheServers()
    assertEqual(formatProfileColor("#3C4170"), "0x3C4170FF")
    assertEqual(formatProfileColor(invalid), "0x3C4170FF", "a missing color reads as the first")
end sub

sub testPersonColorIsTheIdsLastByteOfTheEight()
    assertEqual(formatPersonColor(uid(1)), formatPersonColor(uid(9)))
    assertEqual(formatPersonColor(uid(0)), "0x3C4170FF")
    assertEqual(formatPersonColor(uid(7)), "0x4A6B2EFF")
    assertEqual(formatPersonColor("019ac3e0-5b2a-7c3d-8e4f-0000000000ff"), "0x4A6B2EFF", "0xff is 255")
end sub

sub testChannelCaptionCountsUnwatchedFirst()
    assertEqual(formatChannelCaption({ videoCount: 40, unwatchedCount: 3 }), "3 unwatched")
    assertEqual(formatChannelCaption({ videoCount: 40, unwatchedCount: 0 }), "40 videos")
    assertEqual(formatChannelCaption({ videoCount: 1, unwatchedCount: 0 }), "1 video")
end sub

function movieItem() as object
    return { kind: "movie", parsedTitle: "Heat", metadata: { title: "Heat", releaseDate: "1995-12-15", runtimeMinutes: 170, contentRating: "R" } }
end function

sub testDetailTitles()
    assertEqual(formatDetailTitle(movieItem()), "Heat (1995)")
    assertEqual(formatDetailTitle({ kind: "show", metadata: { title: "Silicon Valley" } }), "Silicon Valley", "no year, no parentheses")
    assertEqual(formatDetailTitle({ kind: "season", seasonNumber: 2, metadata: { releaseDate: "2015-04-12" } }), "Season 2 (2015)")
    assertEqual(formatDetailTitle({ kind: "season", seasonNumber: 2 }, { metadata: { releaseDate: "2016-01-02" } }), "Season 2 (2016)", "first episode's year")
    assertEqual(formatDetailTitle({ kind: "episode", episodeNumber: 6, metadata: { title: "Bachmanity Insanity", releaseDate: "2015-05-31" } }), "6. Bachmanity Insanity", "no year")
    assertEqual(formatDetailTitle({ kind: "episode", parsedTitle: "Pilot" }), "Pilot")
end sub

sub testDetailRatingComesFromTheShowForSeasonsAndEpisodes()
    show = { metadata: { contentRating: "TV-MA" } }
    assertEqual(formatDetailRating(movieItem(), invalid), "R")
    assertEqual(formatDetailRating({ kind: "season", metadata: { contentRating: "PG" } }, show), "TV-MA")
    assertEqual(formatDetailRating({ kind: "episode" }, show), "TV-MA")
    assertEqual(formatDetailRating({ kind: "episode" }, { metadata: {} }), "", "unknown drops the badge")
    assertEqual(formatDetailRating({ kind: "show", metadata: {} }, invalid), "")
end sub

sub testDetailEyebrows()
    show = { metadata: { title: "Silicon Valley" } }
    season = { kind: "season", seasonNumber: 2 }
    assertEqual(formatDetailEyebrow({ kind: "season" }, show, invalid), [{ ref: "show", text: "Silicon Valley" }])
    assertEqual(formatDetailEyebrow({ kind: "episode" }, show, season), [{ ref: "show", text: "Silicon Valley" }, { ref: "season", text: "Season 2" }])
    assertEqual(formatDetailEyebrow(movieItem(), invalid, invalid), [])
end sub

sub testDetailLines()
    assertEqual(formatDetailLine(movieItem(), "Crime, Drama", invalid, invalid), "2h 50m · Crime, Drama")
    assertEqual(formatDetailLine({ kind: "movie" }, "", invalid, invalid), "", "every part missing")
    show = { kind: "show", metadata: { runtimeMinutes: 28 } }
    assertEqual(formatDetailLine(show, "Comedy", 6, invalid), "28m · 6 seasons · Comedy")
    assertEqual(formatDetailLine(show, "", 1, invalid), "28m · 1 season")
    assertEqual(formatDetailLine({ kind: "season", metadata: { runtimeMinutes: 28 } }, "", invalid, 8), "28m · 8 episodes")
    assertEqual(formatDetailLine({ kind: "episode", metadata: { runtimeMinutes: 28, releaseDate: "1999-10-01" } }, "", invalid, invalid), "28m · Oct 1, 1999")
end sub

function fileOf(tracks as object) as object
    return { tracks: tracks }
end function

sub testFormatLineOrderAndIcons()
    file = fileOf([
        { kind: "audio", isDefault: false, language: "fre", channels: 2, channelLayout: "stereo" },
        { kind: "video", height: 2160, hdrFormat: "dolby_vision" },
        { kind: "audio", isDefault: true, language: "eng", channels: 8, channelLayout: "7.1", profile: "Dolby TrueHD + Dolby Atmos" },
        { kind: "subtitle", language: "eng" },
        { kind: "subtitle", language: "eng", title: "SDH" },
        { kind: "subtitle", language: "spa", forced: true }
    ])
    assertEqual(formatFormatLine(file), [
        { icon: "lucide-monitor.png", text: "4K" },
        { icon: "lucide-sun.png", text: "Dolby Vision" },
        { icon: "lucide-volume-2.png", text: "English · 7.1 · Atmos" },
        { icon: "lucide-captions.png", text: "English, Spanish" }
    ])
end sub

sub testFormatLineDropsMissingParts()
    assertEqual(formatFormatLine(invalid), [])
    assertEqual(formatFormatLine(fileOf([])), [])
    assertEqual(formatFormatLine(fileOf([{ kind: "video", height: 720 }])), [{ icon: "lucide-monitor.png", text: "720p" }])
    audio = formatFormatLine(fileOf([{ kind: "audio", isDefault: false, language: "jpn", channels: 2 }]))
    assertEqual(audio, [{ icon: "lucide-volume-2.png", text: "Japanese · Stereo" }], "first audio when none is default; layout from the channel count")
    audio = formatFormatLine(fileOf([{ kind: "audio", isDefault: true, language: "und", channels: 6, channelLayout: "5.1(side)" }]))
    assertEqual(audio, [{ icon: "lucide-volume-2.png", text: "5.1" }], "an undetermined language leaves only the sound type, never the raw layout")
    audio = formatFormatLine(fileOf([{ kind: "audio", isDefault: true, language: "eng", channels: 8, title: "Dolby Atmos" }]))
    assertEqual(audio, [{ icon: "lucide-volume-2.png", text: "English · 7.1" }], "Atmos only from the profile")
    assertEqual(formatFormatLine(fileOf([{ kind: "video", width: 1920, hdrFormat: "hdr10" }])), [{ icon: "lucide-sun.png", text: "HDR10" }], "no resolution without a height")
    subtitles = fileOf([{ kind: "subtitle", language: "eng" }, { kind: "subtitle", language: "spa" }, { kind: "subtitle", language: "fre" }, { kind: "subtitle", language: "ger" }, { kind: "subtitle", language: "spa", title: "SDH" }])
    assertEqual(formatFormatLine(subtitles), [{ icon: "lucide-captions.png", text: "English, Spanish, French, German" }], "every language once, never summed up")
end sub

sub testFormatLineResolutionBands()
    for each c in [[2160, "4K"], [2000, "4K"], [1999, "1080p"], [1080, "1080p"], [1000, "1080p"], [999, "720p"], [700, "720p"], [699, "SD"], [480, "SD"]]
        assertEqual(formatFormatLine(fileOf([{ kind: "video", height: c[0] }]))[0].text, c[1], c[0].ToStr())
    end for
    scope = fileOf([{ kind: "video", width: 1920, height: 804 }])
    assertEqual(formatFormatLine(scope)[0].text, "1080p", "by width or height, as the Video line and the server")
    assertEqual(formatFormatLine(fileOf([{ kind: "video", width: 854, height: 480 }]))[0].text, "SD")
end sub

sub testAProfilesPictureIsItsGravatarElseItsInitialOnItsColorAtAnySize()
    jo = { id: uid(1), kind: "adult", name: "jo", color: "#6B3A2E", avatarUrl: "/api/v2/profiles/1/avatar" }
    assertEqual(formatAvatar(jo, 200), { color: "0x6B3A2EFF", initial: "J", letterSize: 84, url: "/api/v2/profiles/1/avatar" }, "the Gravatar over the initial")
    kid = { id: uid(2), kind: "kid", name: "Theo", color: "#2E6B5B" }
    assertEqual(formatAvatar(kid, 40), { color: "0x2E6B5BFF", initial: "T", letterSize: 16, url: "" }, "no Gravatar: the initial on the color alone")
    assertEqual(formatAvatar({ name: "Wren" }, 52).color, "0x3C4170FF", "no color known: the first")
end sub

sub testATabIsNamedForItsLibraryKind()
    names = []
    for each t in libraryTabs(invalid)
        names.Push(formatTabName(t))
    end for
    assertEqual(names, ["Home", "TV", "Movies", "Music", "YouTube", "Search"])
end sub

sub testAWatchStepsIconIsTheDotAWedgeOfWhatIsLeftOrTheRing()
    assertEqual(formatWatchIcon(0), "lucide-circle-filled.png", "unwatched")
    assertEqual(formatWatchIcon(5), "lucide-circle-wedge-5.png")
    assertEqual(formatWatchIcon(50), "lucide-circle-wedge-50.png")
    assertEqual(formatWatchIcon(95), "lucide-circle-wedge-95.png")
    assertEqual(formatWatchIcon(100), "lucide-circle-52.png", "watched")
    assertEqual(formatWatchIcon(7), "lucide-circle-wedge-10.png", "off the grid of fives: the next one up")
end sub

sub testATileMarksAStepUntilWatched()
    assertEqual(formatWatchMark(0), "lucide-circle-filled.png")
    assertEqual(formatWatchMark(35), "lucide-circle-wedge-35.png")
    assertEqual(formatWatchMark(100), "", "watched: no mark")
    assertEqual(formatWatchMark(-1), "", "no step")
end sub
