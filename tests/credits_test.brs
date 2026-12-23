function labels(rows as object) as object
    out = []
    for each r in rows
        out.Push(r.label)
    end for
    return out
end function

function sources() as object
    return [
        { name: "TMDB", url: "https://www.themoviedb.org", notice: "Uses the TMDB API." }
        { name: "FFmpeg", url: "http://ffmpeg.test:8080/about?x=1", notice: "Converted with FFmpeg." }
    ]
end function

function packages() as object
    return [
        { name: "Lucide", version: "1.95.0", license: "ISC", text: "ISC License" }
        { name: "Zed", version: "2.0.0", license: "MIT", text: "MIT License" }
    ]
end function

sub testTheGeneratedListReadsAsItsPackagesAndAMalformedOneAsNone()
    text = FormatJson(packages())
    assertEqual(creditsPackages(text), packages())
    assertEqual(creditsPackages("not json"), [])
    assertEqual(creditsPackages("{}"), [])
    assertEqual(creditsPackages(FormatJson([{ name: "Lucide", version: "1.95.0", license: "ISC" }])), [], "no license text")
    assertEqual(creditsPackages(FormatJson([{ name: "", version: "1", license: "ISC", text: "t" }])), [], "no name")
end sub

sub testAServiceShowsItsHostInPlaceOfALink()
    assertEqual(creditsHost("https://www.themoviedb.org"), "themoviedb.org")
    assertEqual(creditsHost("https://coverartarchive.org/"), "coverartarchive.org")
    assertEqual(creditsHost("http://ffmpeg.test:8080/about?x=1"), "ffmpeg.test")
    assertEqual(creditsHost("nonsense"), "nonsense")
end sub

sub testCreditsAreTheServicesThenThePackagesEachUnderItsHeading()
    rows = creditsRows(sources(), packages(), "")
    assertEqual(labels(rows), ["Data and services", "TMDB", "FFmpeg", "Open-source software", "Lucide", "Zed"])
    assertEqual([rows[0].heading, rows[3].heading], [true, true])
    assertEqual([rows[1].detail, rows[1].verdict, rows[1].info, rows[1].more], ["Uses the TMDB API.", "themoviedb.org", true, invalid], "shown, never focused")
    assertEqual([rows[2].verdict, rows[2].info], ["ffmpeg.test", true])
    assertEqual([rows[4].key, rows[4].index, rows[4].verdict, rows[4].more, rows[4].info], ["package", 0, "ISC", true, invalid], "a package opens its license")
    assertEqual(rows[5].index, 1)
end sub

sub testASectionWithNoRowsIsLeftOutAndAFailedLoadSaysWhy()
    assertEqual(labels(creditsRows([], packages(), "")), ["Open-source software", "Lucide", "Zed"])
    assertEqual(labels(creditsRows(sources(), [], "")), ["Data and services", "TMDB", "FFmpeg"])
    rows = creditsRows([], packages(), "Can't reach the server.")
    assertEqual([labels(rows)[0], labels(rows)[1], rows[1].labelTone, rows[1].info], ["Data and services", "Can't reach the server.", "accent", true])
end sub

sub testAPackagesLicensePageNamesItsVersionAndLicense()
    assertEqual(creditsMeta(packages()[0]), "Version 1.95.0 · ISC")
end sub
