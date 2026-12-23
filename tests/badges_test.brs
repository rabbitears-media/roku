sub testNoBadgeWhenNothingApplies()
    assertEqual(tileBadges(false, false), [])
    assertEqual(tileBadges(invalid, invalid), [])
end sub

sub testEachBadgeAloneLeavesNoGap()
    assertEqual(tileBadges(true, false), ["lucide-users.png"])
    assertEqual(tileBadges(false, true), ["lucide-sparkles.png"])
end sub

sub testBadgesStackLeftwardFromTheCornerInOneOrder()
    assertEqual(tileBadges(true, true), ["lucide-users.png", "lucide-sparkles.png"])
end sub
