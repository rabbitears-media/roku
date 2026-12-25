' Which household is this Roku in: asked once, after a password sign-in.

' The rows a sign-in result offers, { id, name, label }, the adult's own
' household first; none when they are in only one.
function householdChoices(result as object) as object
    out = []
    offered = result.households
    if offered = invalid or offered.Count() < 2 then return out
    for each h in offered
        label = "Visiting"
        if out.Count() = 0 then label = "Yours"
        out.Push({ id: h.id, name: h.name, label: label })
    end for
    return out
end function

' moveDevice's body for the row of choices picked at i, or invalid for
' the first, the adult's own household, which the Roku is in already.
function householdMove(choices as object, i as integer) as dynamic
    if i = 0 then return invalid
    return { householdId: choices[i].id }
end function

' How a sentence names a household: its own name, else its owner's
' possessive and "household", for a Me without one.
function householdLabel(household as dynamic, owner as string) as string
    if household <> invalid then return household.name
    return possessive(owner) + " household"
end function
