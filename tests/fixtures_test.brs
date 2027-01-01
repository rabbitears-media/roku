' Recorded server answers, tests/fixtures/<set>/, read through the app's own
' readers: 0.60.0, the oldest server this build supports; current, the
' server this build was made for; and future, the current server plus
' fields, values and a feature this build has never seen.

function fixtureSets() as object
    return ["0.60.0", "current", "future"]
end function

' The recorded reply in file of set, as the transport answers it.
function fixtureReply(set as string, file as string) as object
    for each f in ParseJson(ReadAsciiFile("pkg:/fixtures/" + set + "/manifest.json")).files
        if f.file = file then return apiResult(f.status, ReadAsciiFile("pkg:/fixtures/" + set + "/" + file))
    end for
    return apiResult(0, "")
end function

' Runs data, a successful reply of op, through what the app reads of it.
' brs reads a field of invalid as invalid where a Roku stops with an error,
' so what is read is checked, not only that it ran.
sub fixtureRead(op as string, data as object)
    if op = "getHealth"
        assertTrue(mismatchText(data.version), "Health names its version")
        serverHas(data, "diagnostic-report")
        serverHas(data, "request-withdraw")
    else if op = "getMe"
        assertTrue(mismatchUsable("me", { ok: true, data: data }), "Me is usable")
        assertEqual(Type(data.requests), "Boolean", "Me says whether Requests are on")
        assertTrue(not requestsOn(data, true) or data.requests, "Requests show only while Me has them on")
        rememberLaunch({ remember: true, skipPin: false }, data)
        for each p in data.profiles
            for each row in profileHomeRows(p.homeRows)
                assertTrue(mismatchText(row.label), "a Home row's label")
            end for
            segmentsMode(p, "intro")
            segmentsMode(p, "credits")
            profileIsAdult(data.profiles, p.id)
            profileHidesKids(data.profiles, p.id)
        end for
        profileHousehold(data.household, data.profiles)
        profileActive(data, data.activeProfileId)
    else if op = "setProfilePreferences"
        profileHomeRows(data.homeRows)
    else if op = "getHome"
        model = libraryHome(data)
        assertEqual(libraryHomeNotice({ ok: true }, model), "", "Home draws rows")
        for each row in model.rows
            assertTrue(mismatchText(row.title) and { progress: 1, "next": 1, station: 1, title: 1, video: 1 }.DoesExist(row.tiles), "a Home row's title and tiles")
        end for
    else if op = "listLibraries"
        kinds = []
        for each l in data.items
            kinds.Push(l.kind)
        end for
        for each tab in libraryTabs(kinds)
            assertTrue(libraryTabView(tab) <> invalid, "tab " + tab)
        end for
    else if op = "listItems"
        for each i in data.items
            libraryKnownItemKind(i.kind)
            libraryCaption(i, {})
            libraryTileStep(i, {}, {})
        end for
        for each by in librarySorts()
            librarySort(data.items, by)
        end for
        libraryFilter(data.items, { unwatched: true, audience: "everyone" }, {}, {})
    else if op = "getItem"
        libraryKnownItemKind(data.kind)
        libraryCaption(data, {})
        libraryTileStep(data, {}, {})
    else if op = "getShowProgress"
        libraryShowStep(data)
    else if op = "listWatchStates"
        for each s in data.items
            libraryStateStep(s)
        end for
    else if op = "search"
        for each section in searchSections(data)
            assertTrue(libraryTileKinds().DoesExist(section.kind), "a Search section's kind")
        end for
    else if op = "startPlayback"
        for each o in qualityOptions(data, {}, {})
            assertTrue(mismatchText(o.verdict), "a quality option's verdict")
        end for
        assertTrue(mismatchText(qualityPill(data, invalid).text), "the quality pill's verdict")
    end if
end sub

' a. Every recorded answer to an operation the app calls reads without
' error; the failures recorded read as the failures they are.
sub testEveryRecordedAnswerReads()
    ops = apiOperations()
    for each set in fixtureSets()
        for each f in ParseJson(ReadAsciiFile("pkg:/fixtures/" + set + "/manifest.json")).files
            if ops.DoesExist(f.operationId) and Right(f.file, 5) = ".json"
                r = fixtureReply(set, f.file)
                label = set + " " + f.file
                if f.status < 300
                    assertTrue(r.ok, label + " reads")
                    if r.ok then fixtureRead(f.operationId, r.data)
                else
                    assertEqual([r.ok, r.status], [false, f.status], label)
                    assertTrue(mismatchText(r.code), label + " names its code")
                end if
            end if
        end for
    end for
end sub

' b. A launch served from each set reaches Home: Me needs no Health and
' goes home, the tabs keep Home, and Home draws rows.
sub testALaunchFromEachSetReachesHome()
    for each set in fixtureSets()
        me = fixtureReply(set, "getMe.json")
        assertTrue(not mismatchAsks("me", me), set + " Me asks no Health")
        assertEqual(rememberLaunch({ remember: true, skipPin: false }, me.data).go, "home", set + " launch")
        kinds = []
        for each l in fixtureReply(set, "listLibraries.json").data.items
            kinds.Push(l.kind)
        end for
        tabs = libraryTabs(kinds)
        assertEqual(tabs[0], "home", set + " tabs")
        home = fixtureReply(set, "getHome.json")
        model = libraryHome(home.data)
        assertEqual(libraryHomeNotice(home, model), "", set + " Home")
        assertTrue(model.hero <> invalid or model.rows.Count() > 0, set + " Home has rows")
    end for
end sub

sub testASignedOutMeSignsOut()
    for each set in fixtureSets()
        assertTrue(apiSignedOut(fixtureReply(set, "getMe-401.json")), set)
    end for
end sub
