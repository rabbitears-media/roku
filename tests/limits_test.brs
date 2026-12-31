sub testARetryWaitDoublesFromOneSecondUpToThirty()
    waits = []
    wait = 0
    for i = 1 to 7
        wait = limitBackoffMs(wait)
        waits.Push(wait)
    end for
    assertEqual(waits, [1000, 2000, 4000, 8000, 16000, 30000, 30000])
    assertEqual(limitBackoffMs(999), 1000, "below a second starts at one")
    assertEqual(limitBackoffMs(14000), 28000)
    assertEqual(limitBackoffMs(15000), 30000)
    assertEqual(limitBackoffMs(45000), 30000, "never past thirty")
end sub
