#pragma once
#include <functional>
#include <optional>
#include <string>
#include <vector>

/*
 * WorldDef — the world's history (data/world.json): the old King of the red
 * hand split his realm in four and gave each part a piece of his regalia; his
 * empty seat is the fifth realm. The game is a race for the pieces. Loaded by
 * ResourceManager; optional (a data dir without world.json has no realms and
 * no regalia).
 *
 *   king     {title, mark, seat}: seat names a realm ("" = none)
 *   realms   {id, name, land, magic, piece}: piece names a regalia id ("" = none)
 *   regalia  {id, name, item, holder}: item is an items.json id (one piece per
 *            item); holder is the realm that holds it when a campaign begins
 *   history  short lines, display only
 *
 * Who holds each piece during play is the regalia ledger: story flags
 * "holder.<piece>" kept by AdventureSession (a realm id, "hero", "lost", or
 * any name a take_item "to" gives, such as a company).
 */
struct WorldDef {
    struct King    { std::string title, mark, seat; };
    struct Realm   { std::string id, name, land, magic, piece; };
    struct Regalia { std::string id, name, item, holder; };

    King king;
    std::vector<Realm>       realms;
    std::vector<Regalia>     regalia;
    std::vector<std::string> history;

    const Realm*   realm(const std::string& id) const;
    const Regalia* piece(const std::string& id) const;
    const Regalia* pieceForItem(const std::string& itemId) const;   // nullptr = not regalia

    // The ledger flag for a piece: "holder.<piece>".
    static std::string holderFlag(const std::string& pieceId) { return "holder." + pieceId; }
};

// Parse and validate world.json's text. knownItem answers whether an items.json
// id exists. nullopt = success; else the first problem with its path, e.g.
// "regalia[2].holder: unknown realm 'nowhere'".
std::optional<std::string> parseWorldDef(const std::string& text,
                                         const std::function<bool(const std::string&)>& knownItem,
                                         WorldDef& out);
