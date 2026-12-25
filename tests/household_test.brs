sub testOneHouseholdAsksNothing()
    assertEqual(householdChoices({ token: "t", me: {} }).Count(), 0, "no households")
    assertEqual(householdChoices({ token: "t", me: {}, households: [{ id: 1, name: "Jo's household" }] }).Count(), 0, "one household")
end sub

sub testTheOwnHouseholdComesFirstAndTheRestAreVisiting()
    choices = householdChoices({ token: "t", me: {}, households: [{ id: 4, name: "Jo's household" }, { id: 9, name: "Mark's household" }, { id: 2, name: "Sam's household" }] })
    assertEqual(choices.Count(), 3)
    assertEqual(choices[0].id, 4)
    assertEqual(choices[0].name, "Jo's household")
    assertEqual(choices[0].label, "Yours")
    assertEqual(choices[1].id, 9)
    assertEqual(choices[1].label, "Visiting")
    assertEqual(choices[2].label, "Visiting")
end sub

sub testPickingTheOwnHouseholdMovesNothingAndAnotherMovesTheRoku()
    homes = householdChoices({ token: "t", me: {}, households: [{ id: 4, name: "Jo's household" }, { id: 9, name: "Mark's household" }, { id: 2, name: "Sam's household" }] })
    assertEqual(householdMove(homes, 0), invalid, "already there")
    assertEqual(householdMove(homes, 1), { householdId: 9 })
    assertEqual(householdMove(homes, 2), { householdId: 2 })
end sub

sub testAHouseholdIsNamedByItsOwnName()
    assertEqual(householdLabel({ name: "The Rivera House" }, "Ada"), "The Rivera House")
    assertEqual(householdLabel({ name: "Ada" }, "Chris"), "Ada", "a name that is not the owner's")
end sub

sub testAnUnknownHouseholdIsNamedByItsOwnerAlone()
    assertEqual(householdLabel(invalid, "Ada"), "Ada’s household")
    assertEqual(householdLabel(invalid, "Chris"), "Chris’ household")
end sub
