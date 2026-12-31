// Helpers the source-structure tests share.

// The text of the sub or function name in a BrightScript source, "" for none.
export const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
