' The value sets the app compares and sends, by name: first the spec's
' enums, each spelled as the spec spells it, then the app's own.

' FavoriteKind: an item's kind, ItemKind's four among them, and a
' collection's and a playlist's.
function enumKinds() as object
    return { movie: "movie", show: "show", season: "season", episode: "episode", artist: "artist", album: "album", song: "song", video: "video", channel: "channel", collection: "collection", playlist: "playlist" }
end function

' LibraryKind, which PlaylistKind spells the same.
function enumLibraries() as object
    return { movies: "movies", tv: "tv", music: "music", youtube: "youtube" }
end function

' Verdict.
function enumVerdicts() as object
    return { directPlay: "direct_play", remux: "remux", audioTranscode: "audio_transcode", videoTranscode: "video_transcode" }
end function

' ContainerProgressStatus.
function enumProgress() as object
    return { resuming: "resuming", "next": "next", complete: "complete" }
end function

' WatchTogetherHoldStatus; notResponding is the server's alone to send.
function enumReadiness() as object
    return { opening: "opening", starting: "starting", buffering: "buffering", ready: "ready", notResponding: "not_responding" }
end function

' WatchTogetherStatus.
function enumTogether() as object
    return { waiting: "waiting", joined: "joined", ended: "ended" }
end function

' StationStatus.
function enumOnAir() as object
    return { onAir: "on_air", betweenPrograms: "between_programs", offSchedule: "off_schedule" }
end function

' AccountKind.
function enumAccounts() as object
    return { adult: "adult", kid: "kid" }
end function

' The Error codes the app tells apart.
function enumErrors() as object
    return { unauthorized: "unauthorized", pinRequired: "pin_required", pinLocked: "pin_locked", deviceLocked: "device_locked", offAir: "off_air", internal: "internal", requestsOff: "requests_off", available: "available", requestDeclined: "request_declined", upstreamUnavailable: "upstream_unavailable" }
end function

' MediaRequestStatus.
function enumRequestStatuses() as object
    return { pending: "pending", approved: "approved", declined: "declined", processing: "processing", failed: "failed", available: "available" }
end function

' The codes of the failures the app makes itself, which share apiResult's
' code with the server's Error codes; the server's never take these
' values: network, no answer; http, an answer with no Error in it;
' trust, a key check that failed; unsupported, a load or kind this build
' does not know; mismatch, a server that answered with what this build
' can't use, as lib/mismatch.brs says.
function enumAppErrors() as object
    return { network: "network", http: "http", trust: "trust", unsupported: "unsupported", mismatch: "mismatch" }
end function

' The modes a base is reached in, which lib/trust.brs describes: stock,
' the stock CA bundle; pin, the server's own certificate; first, nothing
' verified.
function enumTrustModes() as object
    return { stock: "", pin: "pin", first: "first" }
end function

' What queueAnswer's stop says: done, every action answered; the others as
' it describes.
function enumQueueStops() as object
    return { done: "", offline: "offline", single: "single", unsupported: "unsupported", refused: "refused" }
end function

' linkOutcome's answers.
function enumLinkOutcomes() as object
    return { signIn: "signIn", stale: "stale", wait: "wait", denied: "denied", expired: "expired", mismatch: "mismatch" }
end function
