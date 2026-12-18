.pragma library

function canonical(value) {
    if (value === null || value === undefined)
        return "null";
    if (Array.isArray(value))
        return `[${value.map(item => canonical(item)).join(",")}]`;
    if (typeof value === "object") {
        const keys = Object.keys(value).sort();
        return `{${keys.map(key => `${JSON.stringify(key)}:${canonical(value[key])}`).join(",")}}`;
    }
    return JSON.stringify(value);
}

function deepCopy(value, fallback) {
    return JSON.parse(JSON.stringify(value ?? fallback));
}
