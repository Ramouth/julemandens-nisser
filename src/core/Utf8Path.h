#pragma once
#include <filesystem>
#include <string>

/*
 * utf8Path — a file path given as UTF-8 text, as the engine's paths are (Godot's
 * globalize_path, the JSON data, save names).
 *
 * Open files through it: on Windows a plain std::string path is read in the ANSI
 * code page, so a folder such as C:/Users/Søren/ would not open. On Linux and
 * macOS it is the same path.
 */
inline std::filesystem::path utf8Path(const std::string& path) {
    return std::filesystem::u8path(path);
}
