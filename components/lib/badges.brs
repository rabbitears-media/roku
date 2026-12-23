' The marks a tile draws along its art's bottom trailing edge, nearest the
' corner first, always in this order; a mark that does not apply leaves no
' gap.
function tileBadges(shared as dynamic, smart as dynamic) as object
    out = []
    if shared <> invalid and shared then out.Push("lucide-users.png")
    if smart <> invalid and smart then out.Push("lucide-sparkles.png")
    return out
end function
