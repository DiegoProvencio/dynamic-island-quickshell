.pragma library

// Written by `make shaders`. Qt keeps the shaders it has loaded for as long as
// the island runs, reloads included: a new version needs a new address.
var version = "9f80a29f"

function url(folder, name) { return "file://" + folder + "/assets/shaders/" + name + ".qsb?v=" + version }
