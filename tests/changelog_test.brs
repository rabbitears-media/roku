sub testAnEmptyChangelogHasNoEntries()
    assertEqual(changelogParse("[]"), [])
    assertEqual(changelogEntries("[]"), [])
end sub

sub testEntriesKeepTheFilesNewestFirstOrder()
    text = "[{""date"": ""2026-12-05"", ""changes"": [""Shows What's new."", ""Plays faster.""]}, {""date"": ""2026-11-30"", ""changes"": [""Signs in with a code.""]}]"
    entries = changelogEntries(text)
    assertEqual(entries, [{ date: "2026-12-05", changes: ["Shows What's new.", "Plays faster."] }, { date: "2026-11-30", changes: ["Signs in with a code."] }])
    assertEqual(changelogParse(text), entries)
end sub

sub testALeapDayIsACalendarDay()
    for each day in ["2024-02-29", "2000-02-29", "2026-02-28", "2026-04-30", "2026-12-31"]
        assertEqual(changelogParse("[{""date"": """ + day + """, ""changes"": [""A.""]}]").Count(), 1, day)
    end for
end sub

sub testAMalformedChangelogShowsAsNoneButFailsTheCheck()
    bad = [
        ""
        "[{"
        "{}"
        "[1]"
        "[{""changes"": [""A.""]}]"
        "[{""date"": 20261205, ""changes"": [""A.""]}]"
        "[{""date"": ""Dec 5"", ""changes"": [""A.""]}]"
        "[{""date"": ""2026-13-05"", ""changes"": [""A.""]}]"
        "[{""date"": ""2026-02-30"", ""changes"": [""A.""]}]"
        "[{""date"": ""2026-04-31"", ""changes"": [""A.""]}]"
        "[{""date"": ""2026-02-29"", ""changes"": [""A.""]}]"
        "[{""date"": ""1900-02-29"", ""changes"": [""A.""]}]"
        "[{""date"": ""2026-12-05""}]"
        "[{""date"": ""2026-12-05"", ""changes"": []}]"
        "[{""date"": ""2026-12-05"", ""changes"": [""""]}]"
        "[{""date"": ""2026-12-05"", ""changes"": [7]}]"
        "[{""date"": ""2026-11-30"", ""changes"": [""A.""]}, {""date"": ""2026-12-05"", ""changes"": [""B.""]}]"
        "[{""date"": ""2026-12-05"", ""changes"": [""A.""]}, {""date"": ""2026-12-05"", ""changes"": [""B.""]}]"
        "[{""date"": ""2026-12-05"", ""changes"": [""A.""], ""version"": ""1.0.0""}]"
    ]
    for each text in bad
        assertEqual(changelogParse(text), invalid, text)
        assertEqual(changelogEntries(text), [], text)
    end for
end sub

sub testADateReadsAsItsDayWhateverTheZone()
    assertEqual(changelogDate("2026-12-05"), "December 5, 2026")
    assertEqual(changelogDate("2027-01-01"), "January 1, 2027")
    assertEqual(changelogDate("2026-06-30"), "June 30, 2026")
end sub

sub testADayOver12ChangesOrAChangeOver80CharactersIsOverTheLimits()
    twelve = []
    for i = 1 to 12
        twelve.Push("Change " + i.ToStr() + ".")
    end for
    thirteen = []
    thirteen.Append(twelve)
    thirteen.Push("Change 13.")
    assertEqual(changelogOverLimits([{ date: "2026-12-05", changes: twelve }, { date: "2026-11-30", changes: [string(80, "a")] }]), [])
    assertEqual(changelogOverLimits([{ date: "2026-12-05", changes: thirteen }]), ["2026-12-05 has 13 changes, from Change 13."])
    assertEqual(changelogOverLimits([{ date: "2026-11-30", changes: ["A.", string(81, "a")] }]), ["2026-11-30 change over 80 characters: " + string(81, "a")])
end sub

' brs.test.mjs puts the root changelog where the package does.
sub testTheShippedChangelogIsWellFormed()
    assertTrue(changelogParse(ReadAsciiFile("pkg:/changelog-roku.json")) <> invalid, "changelog-roku.json is an array, newest first, of { date: YYYY-MM-DD, changes: [sentence] }")
    assertEqual(changelogOverLimits(changelogRead()), [], "changelog-roku.json has at most 12 changes a day, each at most 80 characters")
end sub

' Each day of entries with more than 12 changes, and each change over 80
' characters, named by its date.
function changelogOverLimits(entries as object) as object
    over = []
    for each e in entries
        if e.changes.Count() > 12 then over.Push(e.date + " has " + e.changes.Count().ToStr() + " changes, from " + e.changes[12])
        for each change in e.changes
            if Len(change) > 80 then over.Push(e.date + " change over 80 characters: " + change)
        end for
    end for
    return over
end function

sub testWhatsNewReadsTheShippedChangelog()
    assertTrue(changelogRead().Count() > 0, "the entries of pkg:/changelog-roku.json")
end sub
