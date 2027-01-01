' Request building and response handling for the server's REST API, free of
' roUrlTransfer so the test interpreter runs them.

' Every operation the app calls, as [method, path]. tests/spec.test.mjs fails
' when one is missing from openapi.yaml.
function apiOperations() as object
    return {
        getHealth: ["GET", "/health"]
        signIn: ["POST", "/auth/sign-in"]
        signOut: ["POST", "/auth/sign-out"]
        getMe: ["GET", "/me"]
        getCredits: ["GET", "/credits"]
        moveDevice: ["PUT", "/me/household"]
        getUpNext: ["GET", "/profiles/{profileId}/up-next/{itemId}"]
        setProfilePreferences: ["PUT", "/profiles/{profileId}/preferences"]
        createDeviceLink: ["POST", "/device-links"]
        pollDeviceLink: ["GET", "/device-links/{linkId}"]
        getDeviceLinkQr: ["GET", "/device-links/{linkId}/qr"]
        unlockProfile: ["POST", "/profiles/{profileId}/unlock"]
        lockDevice: ["POST", "/me/lock"]
        listTrackLanguages: ["GET", "/track-languages"]
        listFavorites: ["GET", "/profiles/{profileId}/favorites"]
        getFavorite: ["GET", "/profiles/{profileId}/favorites/{itemId}"]
        putFavorite: ["PUT", "/profiles/{profileId}/favorites/{itemId}"]
        deleteFavorite: ["DELETE", "/profiles/{profileId}/favorites/{itemId}"]
        listWatchStates: ["GET", "/profiles/{profileId}/watch-state"]
        getHome: ["GET", "/profiles/{profileId}/home"]
        listShowProgress: ["GET", "/profiles/{profileId}/show-progress"]
        getShowProgress: ["GET", "/profiles/{profileId}/show-progress/{showId}"]
        getWatchState: ["GET", "/profiles/{profileId}/watch-state/{itemId}"]
        putWatchState: ["PUT", "/profiles/{profileId}/watch-state/{itemId}"]
        dismissWatchState: ["DELETE", "/profiles/{profileId}/watch-state/{itemId}/position"]
        putWatchStates: ["PUT", "/profiles/{profileId}/watch-state/batch"]
        search: ["GET", "/search"]
        listItems: ["GET", "/items"]
        getItem: ["GET", "/items/{itemId}"]
        setAudience: ["PUT", "/items/{itemId}/audience"]
        clearAudience: ["DELETE", "/items/{itemId}/audience"]
        listActiveOccasions: ["GET", "/profiles/{profileId}/occasions"]
        listGenres: ["GET", "/genres"]
        getItemCredits: ["GET", "/items/{itemId}/credits"]
        getItemRelated: ["GET", "/items/{itemId}/related"]
        checkPlayability: ["POST", "/items/{itemId}/playability"]
        listMediaFiles: ["GET", "/media-files"]
        startPlayback: ["POST", "/playback/sessions"]
        endPlayback: ["DELETE", "/playback/sessions/{sessionId}"]
        updatePlaybackDisplay: ["PUT", "/playback/sessions/{sessionId}/display"]
        updatePlaybackAudioRoute: ["PUT", "/playback/sessions/{sessionId}/audio-route"]
        updatePlaybackNetwork: ["PUT", "/playback/sessions/{sessionId}/network"]
        reportPlaybackThroughput: ["PUT", "/playback/sessions/{sessionId}/throughput"]
        selectPlaybackTracks: ["PUT", "/playback/sessions/{sessionId}/tracks"]
        reportPlaybackEvent: ["POST", "/playback/sessions/{sessionId}/events"]
        reportPlaybackPosition: ["PUT", "/playback/sessions/{sessionId}/position"]
        listPlaybackSessions: ["GET", "/playback/sessions"]
        getPlaybackSession: ["GET", "/playback/sessions/{sessionId}"]
        movePlaybackSession: ["POST", "/playback/sessions/{sessionId}/move"]
        startLocalCheck: ["POST", "/local-checks"]
        confirmLocalCheck: ["POST", "/local-checks/{checkId}/confirmation"]
        listEvents: ["GET", "/events"]
        listLibraries: ["GET", "/libraries"]
        listMusicArtists: ["GET", "/music/artists"]
        getMusicArtist: ["GET", "/music/artists/{artistId}"]
        listMusicAlbums: ["GET", "/music/albums"]
        getMusicAlbum: ["GET", "/music/albums/{albumId}"]
        listMusicSongs: ["GET", "/music/songs"]
        listPlaylists: ["GET", "/profiles/{profileId}/playlists"]
        createPlaylist: ["POST", "/profiles/{profileId}/playlists"]
        addPlaylistEntry: ["POST", "/profiles/{profileId}/playlists/{playlistId}/entries"]
        addPlaylistEntries: ["POST", "/profiles/{profileId}/playlists/{playlistId}/entries/batch"]
        getPlaylistProgress: ["GET", "/profiles/{profileId}/playlists/{playlistId}/progress"]
        putPlaylistProgress: ["PUT", "/profiles/{profileId}/playlists/{playlistId}/progress"]
        deletePlaylistProgress: ["DELETE", "/profiles/{profileId}/playlists/{playlistId}/progress"]
        getCollectionProgress: ["GET", "/profiles/{profileId}/collections/{collectionId}/progress"]
        putCollectionProgress: ["PUT", "/profiles/{profileId}/collections/{collectionId}/progress"]
        deleteCollectionProgress: ["DELETE", "/profiles/{profileId}/collections/{collectionId}/progress"]
        getPlaylist: ["GET", "/profiles/{profileId}/playlists/{playlistId}"]
        listPlaylistEntries: ["GET", "/profiles/{profileId}/playlists/{playlistId}/entries"]
        listPlaylistPlayOrder: ["GET", "/profiles/{profileId}/playlists/{playlistId}/play-order"]
        listCollections: ["GET", "/collections"]
        getCollection: ["GET", "/collections/{collectionId}"]
        listCollectionMovies: ["GET", "/collections/{collectionId}/movies"]
        listYouTubeChannels: ["GET", "/youtube/channels"]
        getYouTubeChannel: ["GET", "/youtube/channels/{channelId}"]
        listYouTubeVideos: ["GET", "/youtube/videos"]
        getYouTubeVideo: ["GET", "/youtube/videos/{videoId}"]
        getYouTubeVideoRelated: ["GET", "/youtube/videos/{videoId}/related"]
        putYouTubeChannelWatchState: ["PUT", "/profiles/{profileId}/youtube/channels/{channelId}/watch-state"]
        openWatchTogether: ["POST", "/watch-together"]
        listWatchTogethers: ["GET", "/watch-together"]
        getWatchTogether: ["GET", "/watch-together/{watchTogetherId}"]
        leaveWatchTogether: ["DELETE", "/watch-together/{watchTogetherId}"]
        joinWatchTogether: ["POST", "/watch-together/{watchTogetherId}/join"]
        setWatchTogetherState: ["PUT", "/watch-together/{watchTogetherId}/state"]
        reportWatchTogetherReadiness: ["PUT", "/watch-together/{watchTogetherId}/readiness"]
        listStations: ["GET", "/stations"]
        getStation: ["GET", "/stations/{stationId}"]
        startStationPlayback: ["POST", "/stations/{stationId}/playback"]
        reportClientErrors: ["POST", "/client-errors"]
        replaySyncActions: ["POST", "/sync/actions"]
        getDiscover: ["GET", "/discover"]
        searchDiscover: ["GET", "/discover/search"]
        getDiscoverMovie: ["GET", "/discover/movies/{tmdbId}"]
        getDiscoverShow: ["GET", "/discover/shows/{tmdbId}"]
        listRequests: ["GET", "/requests"]
        createRequest: ["POST", "/requests"]
        getRequest: ["GET", "/requests/{requestId}"]
        deleteRequest: ["DELETE", "/requests/{requestId}"]
    }
end function

' A discovery reply's address, or an address the server gave, as a URL
' base. A bare host gets plain HTTP on the server's default port.
function apiServerBase(text as string) as string
    base = text.Trim()
    if base = "" then return ""
    if Instr(1, base, "://") = 0
        base = "http://" + base
        if Instr(Len("http://") + 1, base, ":") = 0 then base = base + ":" + limitPort().ToStr()
    end if
    while Mid(base, Len(base)) = "/"
        base = Left(base, Len(base) - 1)
    end while
    return base
end function

' Whether a password, link code or token may go to base: over https, or
' over plain HTTP only to a host a local network alone reaches.
function apiSecure(base as string) as boolean
    if LCase(Left(base, 8)) = "https://" then return true
    return LCase(Left(base, 7)) = "http://" and apiLocal(base)
end function

' Whether base names a host a local network alone reaches.
function apiLocal(base as string) as boolean
    scheme = Instr(1, base, "://")
    if scheme = 0 then return false
    host = LCase(base.Mid(scheme + 2))
    for each c in ["/", "?", "#"]
        i = Instr(1, host, c)
        if i > 0 then host = Left(host, i - 1)
    end for
    parts = host.Split("@")
    host = parts[parts.Count() - 1]
    if Left(host, 1) = "["
        bracket = Instr(1, host, "]")
        if bracket = 0 then return false
        host = host.Mid(1, bracket - 2)
        return host = "::1" or Left(host, 2) = "fc" or Left(host, 2) = "fd" or Left(host, 4) = "fe80"
    end if
    host = host.Split(":")[0]
    if host = "localhost" or Right(host, 6) = ".local" then return true
    labels = host.Split(".")
    if labels.Count() <> 4 then return false
    for each label in labels
        n = label.ToInt()
        if n.ToStr() <> label or n < 0 or n > 255 then return false
    end for
    a = labels[0].ToInt()
    b = labels[1].ToInt()
    return a = 10 or a = 127 or (a = 192 and b = 168) or (a = 169 and b = 254) or (a = 172 and b >= 16 and b <= 31)
end function

' The method, server-relative path with query, and JSON body of one
' operation; invalid for an unknown operation or a missing path parameter.
function apiRequest(name as string, params = {} as object, query = {} as object, body = invalid as dynamic) as dynamic
    op = apiOperations()[name]
    if op = invalid then return invalid
    path = op[1]
    for each key in params
        path = path.Replace("{" + apiName(key) + "}", apiText(params[key]))
    end for
    if Instr(1, path, "{") > 0 then return invalid
    pairs = []
    for each key in query.Keys()
        ' An array is a repeated parameter, as the spec gives listEvents' kinds.
        values = query[key]
        if Type(values) <> "roArray" then values = [values]
        for each v in values
            pairs.Push(apiName(key) + "=" + apiText(v).EncodeUriComponent())
        end for
    end for
    ' The app waits for everyone in every Watch together it takes part in.
    if name = "getWatchTogether" or name = "setWatchTogetherState" or name = "joinWatchTogether" then pairs.Push("waits=true")
    if pairs.Count() > 0 then path = path + "?" + pairs.Join("&")
    text = ""
    if body <> invalid then text = FormatJson(apiSpelled(body))
    return { method: op[0], path: "/api/v2" + path, body: text }
end function

' The spec's info.version this build was made from, the server version it
' was built for; make spec sets it, and tests/spec.test.mjs holds it to
' openapi.yaml.
function queueApiVersion() as string
    return "0.64.0"
end function

' The headers every request carries: the app version, which error reports
' name, the device model, and this client's name with the server version it
' was built for, which a server compares to its floor for the client.
function apiClientHeaders(app as object, device as object) as object
    return { "X-Client-Version": app.GetVersion(), "X-Device-Model": device.GetModelDisplayName(), "X-Client-Name": "roku", "X-Client-Api-Version": queueApiVersion() }
end function

' The address of path, from server data, on base, the server's or its home
' address; "" unless path is one on that host: a single leading /, no @ or
' \, no control character. Every request or image that carries the token
' or reaches the server joins its address through here.
function apiJoin(base as string, path as string) as string
    if Left(path, 1) <> "/" or Mid(path, 2, 1) = "/" then return ""
    if m.apiJoinRefused = invalid then m.apiJoinRefused = CreateObject("roRegex", "[\x00-\x1F\x7F@\\]", "")
    if m.apiJoinRefused.IsMatch(path) then return ""
    return base + path
end function

' Whether url is server's address joined to a path apiJoin accepts.
function apiOnServer(server as string, url as string) as boolean
    if server = "" or Left(url, Len(server)) <> server then return false
    return apiJoin(server, Mid(url, Len(server) + 1)) = url
end function

' "" when obj has no image under key, which leaves the placeholder.
function apiArtPath(obj as dynamic, key as string) as string
    if obj <> invalid and obj[key] <> invalid then return obj[key]
    return ""
end function

' Every camelCase name the spec gives a property or parameter, keyed in lower
' case. A Roku stores a literal's unquoted keys and dot-assigned keys in lower
' case, so whatever the app sends is spelled from here; tests/spec.test.mjs
' fails when the spec has a name this lacks.
function apiNames() as object
    if m.apiNames <> invalid then return m.apiNames
    m.apiNames = {}
    names = [
        "accountId", "activeProfileId", "activeTranscodes", "addedAt", "adultId", "albumArtistId"
        "albumCount", "albumId", "albumTitle", "artItemId", "artistId", "artistName", "audioAction"
        "audioCodec", "audioCodecs", "audioLanguage", "audioRoute", "audioTrackId", "avatarUrl", "backdropPath", "backdropUrl"
        "badReason", "bifUrl", "bitDepth", "bufferGoalSeconds", "bufferMs", "channelId", "channelLayout", "channelPosterUrl", "channelTitle"
        "checkId", "clientId", "clientSecret", "clientSecretSet", "collectionId", "colorPrimaries"
        "colorTransfer", "contentRating", "conversionId", "cpuModel", "cpuPercent", "createdAt", "currentEntry"
        "currentPassword", "currentRung", "dataDir", "databasePath", "decidedAt", "deviceId", "deviceName"
        "discNumber", "discoveredLocally", "dismissedAt", "diskFreeBytes", "diskTotalBytes", "downloadId", "durationMs"
        "editionId", "editionName", "effectiveAtMs", "effectivePositionMs", "endMs", "endedAt", "endsAt", "entryId", "episodeNumber"
        "expiresAt", "expiresInDays", "externalId", "fetchedAt", "ffmpegCommand", "filterMode"
        "finishedAt", "firstEpisodeYear", "floorMs", "folderId", "forKids", "fromAvatarUrl", "fromColor", "frameRate", "frameUrl", "fromName", "fromProfileId", "fromSessionId", "genreId", "hasPin"
        "hdrFormat", "hdrFormats", "headshotUrl", "hideKidsContent", "householdId", "householdIds", "householdName", "identityId", "identityReviewId", "ifModifiedAt", "imageUrl", "inProgress"
        "intervalMs", "intervalSeconds", "inviteExpiresAt", "invitedBy", "isAdmin", "isDefault"
        "isForced", "itemCount", "itemId", "itemIds", "itemKind", "joinBy", "joinCode", "joinCodeId", "joinMsLeft"
        "joinedAt", "kidNames", "kidsContent", "kidsContentOverride", "lastPlayedAt", "lastRun", "lastScannedAt"
        "lastSeenAt", "lastVideoOn", "libraryId", "linkId", "linksByEmail", "lowData", "maxBitDepth"
        "maxBitrate", "maxFrameRate", "maxHeight", "maxItems", "maxLength", "maxLevel", "maxSampleRate"
        "maxTranscodes", "maxWidth", "measuredBitrate", "mediaFileId", "memoryBytes", "memoryTotalBytes"
        "memoryUsedBytes", "metadataMode", "metadataSource", "minItems", "missingAt", "modifiedAt", "movedToDeviceName", "movieCeiling", "movieCount"
        "musicBrainzId", "newOwnerName", "newPassword", "nextEpisodeId", "nextOffset", "nextRunAt", "offerId", "onAir"
        "openedAt", "operationId", "otherAccountId", "ownerId", "ownerName", "parentId", "parsedTitle", "parsedYear", "passthroughCodecs"
        "pausedById", "pausedByName", "personId", "pinLocked", "pixelFormat", "playCount"
        "playedAt", "playlistId", "pollToken", "positionMs", "posterPath", "posterUrl", "probedAt", "probeError", "probeFailedAt", "profileId", "profileKind", "profileName"
        "profileIds", "profilePath", "providerId", "publishedOn", "raisedAt", "readAheadSeconds", "refreshRate", "releaseDate"
        "requestBody", "requestId", "requiredGroup", "resumesAt", "returnTo", "revokedAt", "rttMs", "runId", "runRequestedAt"
        "rungBitrate", "rungHeight", "runtimeMinutes", "runtimeMs", "sampleRate", "scanHour"
        "seasonNumber", "securitySchemes", "seekPreviewId", "segmentFormats", "serverName"
        "serverTime", "serverTimeMs", "serverWide", "sessionId", "setupRequired", "shareProfileId", "showId", "signIn", "sizeBytes"
        "songCount", "songId", "sortName", "sortTitle", "sourceUrl", "stallCount", "startMs", "startedAt"
        "startsAt", "stationId", "storageTotalBytes", "storageUsedBytes", "streamIndex", "streamKey", "streamKind"
        "streamUrl", "subtitleAction", "subtitleFormats", "subtitleIsText", "subtitleLanguage", "subtitleTrackId"
        "taskId", "tasksPaused", "thisDevice", "tmdbConfigured", "tmdbId", "tmdbKey", "toName", "toProfileId", "trackId", "trackNumber"
        "transcodeCacheBytes", "transcodeCacheCapBytes", "transcodeReason", "tvCeiling", "uniqueItems"
        "unwatchedCount", "upNext", "usedAt", "videoAction", "videoCodecs", "videoCount"
        "videoId", "videoToolbox", "watchFiles", "watchTogetherId"
        "anchorDate", "daysAfter", "daysBefore", "firstDate", "keywordIds", "lastDate"
        "occasionId", "sampleRateHz", "actingProfileId", "apiMax", "apiMin", "apiVersion", "changedAt", "createdBy"
        "fileModifiedAt", "modifiedBy", "ownPlaylistId", "collectionProgress", "playlistProgress", "schemaMax", "schemaMin", "appVersion", "minLength", "osVersion"
        "playDays", "publicUrl", "secondsLeft", "skipBackSeconds", "skipForwardSeconds", "homeRows", "timeZone"
        "deviceCookie", "showProgress", "watchState"
        "accountName", "apiKey", "apiKeyId", "fromHomeNetwork", "lastUsedAt", "passwordReset", "passwordSet"
        "setupFromHere", "shownAudience"
        "bitrateBps", "clientIp", "deviceAccountId", "deviceModel", "endMessage", "endReason", "endedById", "endedByName"
        "measuredBitrateBps", "pauseChangedAt", "rungBitrateBps", "serverId", "showIds", "showTitle", "stationName", "telemetryAt"
        "videoCodec", "videoHeight", "videoWidth", "driftMs", "holdId"
        "friendsSince", "serverKey", "spkiSha256"
        "afterVersion", "hasClientSecret", "hasPassword", "hasTmdbKey", "mediaCookie", "ownerAccountId", "ownerHouseholdId", "videoEncoder"
        "airDate", "baseUrl", "extensionId", "extensionNames", "externalRef", "importedAt", "lastAttemptAt", "lastError", "lastStatus"
        "managedBy", "ownTmdbKey", "pairingCode", "requestedAt", "requestsAutoApprove", "requestsEnabled", "sentAt", "serverUrl"
        "tvdbId", "unknownOperations", "useGravatar", "webhookId"
        "multipleOf", "seasonId", "seasonProgress", "watchStep"
        "creditsSkip", "introSkip", "skipSegments"
    ]
    for each name in names
        m.apiNames[LCase(name)] = name
    end for
    return m.apiNames
end function

function apiName(key as string) as string
    name = apiNames()[LCase(key)]
    if name = invalid then return key
    return name
end function

' value with every object key, at any depth, spelled as the spec spells it.
function apiSpelled(value as dynamic) as dynamic
    t = type(value)
    if t = "roAssociativeArray"
        out = {}
        for each key in value
            out.AddReplace(apiName(key), apiSpelled(value[key]))
        end for
        return out
    else if t = "roArray"
        out = []
        for each v in value
            out.Push(apiSpelled(v))
        end for
        return out
    end if
    return value
end function

' startPlayback's body. A choice left out is the server's: no editionId
' plays the default edition, no positionMs resumes from the watch state.
function apiPlaybackBody(a as object, snapshot as object) as object
    body = { profileId: a.profileId, itemId: a.itemId, snapshot: snapshot }
    for each key in ["editionId", "positionMs", "audioTrackId", "playlistId", "index", "collectionId"]
        if a[key] <> invalid then body.AddReplace(key, a[key])
    end for
    return body
end function

' startStationPlayback's body: the server picks the program and the live
' position, so only the snapshot and tracks the viewer chose go.
function apiStationBody(a as object, snapshot as object) as object
    body = { snapshot: snapshot }
    for each key in ["audioTrackId", "subtitleTrackId"]
        if a[key] <> invalid then body.AddReplace(key, a[key])
    end for
    return body
end function

' selectPlaybackTracks's body. The selection replaces the session's, so it
' repeats the audio track the viewer chose; subtitle is a track id, or off
' or forced, which name none.
function apiTrackBody(audioTrackId as dynamic, subtitle as string) as object
    body = {}
    if audioTrackId <> invalid then body.AddReplace("audioTrackId", audioTrackId)
    if subtitle <> "off" and subtitle <> "forced" then body.AddReplace("subtitleTrackId", subtitle)
    return body
end function

' Whether text is an id as the spec's Id pattern writes one, a UUIDv7 in
' lowercase; the server answers 400 to any other.
function apiId(text as string) as boolean
    return CreateObject("roRegex", "^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$", "").IsMatch(text)
end function

' The index into a palette of count that id picks: its last byte, random in
' a UUIDv7, as the server picks a profile's color.
function apiIdPick(id as string, count as integer) as integer
    return Val(Right(id, 2), 16) mod count
end function

' A response as { ok, status, data, code, message }. A status of zero or
' below is roUrlTransfer's own failure: the server was never reached. A
' 429's message reads its Retry-After seconds, in whole minutes. A success
' whose body is not JSON is a failure: something else answered.
function apiResult(status as integer, text as string, retryAfter = "" as string) as object
    data = invalid
    if text <> "" then data = ParseJson(text)
    if status >= 200 and status < 300
        if text = "" or data <> invalid then return { ok: true, status: status, data: data, code: "", message: "" }
        return apiUnreadable(status)
    end if
    if status <= 0 then return { ok: false, status: status, data: invalid, code: enumAppErrors().network, message: "Can't reach the server." }
    r = { ok: false, status: status, data: invalid, code: enumAppErrors().http, message: "The server answered " + status.ToStr() + "." }
    if Type(data) = "roAssociativeArray" and data.code <> invalid then r = { ok: false, status: status, data: data, code: data.code, message: data.message }
    if status = 429
        later = "a few minutes"
        minutes = (Int(Val(retryAfter)) + 59) \ 60
        if minutes = 1 then later = "1 minute"
        if minutes > 1 then later = minutes.ToStr() + " minutes"
        r.message = "Too many attempts. Try again in " + later + "."
    end if
    return r
end function

' A reply at status whose body is not what the app reads.
function apiUnreadable(status as integer) as object
    return { ok: false, status: status, data: invalid, code: enumAppErrors().http, message: "The server's answer could not be read." }
end function

' What a load answers when asked for what this build cannot do: a load it
' lacks, or a kind a later server added.
function apiUnsupported() as object
    return { ok: false, status: 0, data: invalid, code: enumAppErrors().unsupported, message: "This app can't show this yet." }
end function

' How long a call to op with query waits on the server before it counts as
' out of reach. The server holds a poll up to 25 seconds; the check for the
' title playing on another device gives up within 3, so it plays unasked.
function apiWaitMs(op as string, query as object) as integer
    if query.DoesExist("after") or query.DoesExist("afterVersion") then return limitWaitMs("poll")
    if op = "listPlaybackSessions" then return limitWaitMs("sessions")
    return limitWaitMs("request")
end function

' Whether a reply found the device locked at Who's watching, which then
' answers nothing but the picker's own calls until a profile is picked.
function apiLocked(r as object) as boolean
    return r.code = enumErrors().deviceLocked
end function

' Whether a reply says the server no longer knows the device. Only its own
' code says so; a proxy's 401 does not.
function apiSignedOut(r as object) as boolean
    return r.code = enumErrors().unauthorized
end function

' The "list" load for the batch after one that stopped at offset, keeping
' the list's sort and filter; invalid when no rows remain.
function apiNextBatch(op as string, params as object, query as object, offset as dynamic) as dynamic
    if offset = invalid then return invalid
    return { op: op, params: params, query: query, offset: offset }
end function

' Whether the batch rest names loads now: one remains, none is in flight,
' and focus has come within a server page of the last loaded row.
function apiBatchDue(focused as integer, loaded as integer, rest as dynamic, loading as boolean) as boolean
    return rest <> invalid and not loading and focused >= loaded - 200
end function

' The composite loads that do more than read: each writes, or starts a
' playback session, and runs to its end.
function apiLoadWrites() as object
    return { markAll: "write", update: "write", bif: "write", dropBif: "write", cacheClear: "write", checked: "write", play: "session", song: "session", station: "session" }
end function

' Whether the composite load name only reads, so a task running it may be
' stopped when a newer call supersedes it.
function apiLoadReads(name as string) as boolean
    return not apiLoadWrites().DoesExist(name)
end function

' Whether a call a newer one supersedes is stopped: a read load, or a held
' Watch together or events poll, a read whose thread would wait out the hold.
function apiStopsDropped(request as object) as boolean
    if request.load <> invalid then return apiLoadReads(request.load)
    return request.op = "getWatchTogether" or request.op = "listEvents"
end function

' Whether a request answers again when the server's answer differs from
' the kept one it was first answered with: only one a view draws from, as
' netDraw marks it, and only a read, so that no handler that opens a view,
' plays or writes hears twice.
function apiAnswersAgain(request as object) as boolean
    return request.again = true and apiReads(request)
end function

' Whether a request, a load or an operation, only reads.
function apiReads(request as object) as boolean
    if request.load <> invalid then return apiLoadReads(request.load)
    op = apiOperations()[request.op]
    return op <> invalid and op[0] = "GET"
end function

' Whether the composite load name starts a session, which a caller that
' drops it ends.
function apiLoadStartsSession(name as string) as boolean
    return apiLoadWrites()[name] = "session"
end function

' The session a load that starts one opened, from its result; invalid for
' any other load, or when none opened.
function apiStartedSession(name as string, r as object) as dynamic
    if not apiLoadStartsSession(name) or not r.ok or r.data = invalid then return invalid
    if name = "song" then return r.data.sessionId
    if r.data.stream <> invalid then return r.data.stream.sessionId
    return invalid
end function

function apiText(value as dynamic) as string
    if value = invalid then return ""
    if Type(value) = "String" or Type(value) = "roString" then return value
    return value.ToStr()
end function
