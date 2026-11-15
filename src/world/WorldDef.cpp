// WorldDef.cpp — the world's history and the King's regalia (see WorldDef.h).
#include "WorldDef.h"
#include <nlohmann/json.hpp>
#include <set>

using json = nlohmann::json;

const WorldDef::Realm* WorldDef::realm(const std::string& id) const {
    for (const auto& r : realms) if (r.id == id) return &r;
    return nullptr;
}

const WorldDef::Regalia* WorldDef::piece(const std::string& id) const {
    for (const auto& p : regalia) if (p.id == id) return &p;
    return nullptr;
}

const WorldDef::Regalia* WorldDef::pieceForItem(const std::string& itemId) const {
    for (const auto& p : regalia) if (p.item == itemId) return &p;
    return nullptr;
}

namespace {

// j[key] as a string; required = must be present and not empty.
std::optional<std::string> text(const json& j, const char* key, const std::string& where, bool required,
                                std::string& out) {
    if (!j.contains(key)) {
        if (required) return where + "." + key + ": missing";
        out.clear();
        return std::nullopt;
    }
    if (!j[key].is_string()) return where + "." + key + ": wants a string";
    out = j[key].get<std::string>();
    if (required && out.empty()) return where + "." + key + ": empty";
    return std::nullopt;
}

} // namespace

std::optional<std::string> parseWorldDef(const std::string& source,
                                         const std::function<bool(const std::string&)>& knownItem,
                                         WorldDef& out) {
    out = {};
    json root;
    try { root = json::parse(source); }
    catch (const json::exception& e) { return std::string("JSON parse error: ") + e.what(); }
    if (!root.is_object()) return "the world is an object";

    const json king = root.value("king", json::object());
    if (!king.is_object()) return "king: wants an object";
    if (auto err = text(king, "title", "king", false, out.king.title)) return err;
    if (auto err = text(king, "mark", "king", false, out.king.mark)) return err;
    if (auto err = text(king, "seat", "king", false, out.king.seat)) return err;

    for (const char* list : {"realms", "regalia", "history"})
        if (root.contains(list) && !root[list].is_array()) return std::string(list) + ": wants a list";

    const json realms = root.value("realms", json::array());
    for (size_t i = 0; i < realms.size(); ++i) {
        const std::string at = "realms[" + std::to_string(i) + "]";
        if (!realms[i].is_object()) return at + ": wants an object";
        WorldDef::Realm r;
        if (auto err = text(realms[i], "id", at, true, r.id)) return err;
        if (auto err = text(realms[i], "name", at, true, r.name)) return err;
        if (auto err = text(realms[i], "land", at, false, r.land)) return err;
        if (auto err = text(realms[i], "magic", at, false, r.magic)) return err;
        if (auto err = text(realms[i], "piece", at, false, r.piece)) return err;
        if (out.realm(r.id)) return at + ".id: '" + r.id + "' twice";
        out.realms.push_back(std::move(r));
    }

    const json regalia = root.value("regalia", json::array());
    for (size_t i = 0; i < regalia.size(); ++i) {
        const std::string at = "regalia[" + std::to_string(i) + "]";
        if (!regalia[i].is_object()) return at + ": wants an object";
        WorldDef::Regalia p;
        if (auto err = text(regalia[i], "id", at, true, p.id)) return err;
        if (auto err = text(regalia[i], "name", at, true, p.name)) return err;
        if (auto err = text(regalia[i], "item", at, true, p.item)) return err;
        if (auto err = text(regalia[i], "holder", at, true, p.holder)) return err;
        if (out.piece(p.id)) return at + ".id: '" + p.id + "' twice";
        if (!knownItem(p.item)) return at + ".item: unknown item '" + p.item + "'";
        if (out.pieceForItem(p.item)) return at + ".item: '" + p.item + "' is already another piece";
        if (!out.realm(p.holder)) return at + ".holder: unknown realm '" + p.holder + "'";
        out.regalia.push_back(std::move(p));
    }

    // Each realm's piece is a piece of the regalia, and no two realms share one.
    std::set<std::string> claimed;
    for (size_t i = 0; i < out.realms.size(); ++i) {
        const std::string& piece = out.realms[i].piece;
        if (piece.empty()) continue;
        const std::string at = "realms[" + std::to_string(i) + "].piece";
        if (!out.piece(piece)) return at + ": unknown piece '" + piece + "'";
        if (!claimed.insert(piece).second) return at + ": '" + piece + "' belongs to another realm";
    }
    if (!out.king.seat.empty() && !out.realm(out.king.seat))
        return "king.seat: unknown realm '" + out.king.seat + "'";

    const json history = root.value("history", json::array());
    for (size_t i = 0; i < history.size(); ++i) {
        if (!history[i].is_string()) return "history[" + std::to_string(i) + "]: wants a string";
        out.history.push_back(history[i].get<std::string>());
    }
    return std::nullopt;
}
