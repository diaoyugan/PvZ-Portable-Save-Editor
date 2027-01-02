"""Local differential check. Run python Tools/compare.py with the private fixtures installed."""
import base64
import json
import os
from pathlib import Path
import runpy
import struct
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SAMPLES = ROOT / "Samples" / "0.3.2"
UPSTREAM = ROOT / "PvZ-Portable"


def require(ok, label):
    if not ok:
        raise ValueError(f"Comparison failed: {label}")


def converter(name, revision):
    path = f"scripts/pvzp-{name}-converter.py"
    expected = subprocess.check_output(["git", "show", f"{revision}:{path}"], cwd=UPSTREAM)
    actual = (UPSTREAM / path).read_bytes()
    require(expected.replace(b"\r\n", b"\n") == actual.replace(b"\r\n", b"\n"), path)
    return runpy.run_path(str(UPSTREAM / path))


def level_values(v, doc):
    # Compare each decoded value in its native width, including float bit
    # patterns and enum numbers. Do not compare YAML display strings.
    result = {}
    sections = doc["sections"]
    board = v["write_board"](sections["board"], "board", [])
    for number, value in v["parse_tlv_fields"](board).items():
        result[f"board/{number}"] = value
    for chunk, (key, kind) in v["CHUNK_SECTIONS"].items():
        if kind == "board":
            continue
        number = v["CHUNK_IDS"][chunk]
        hoist = False
        if kind == "array":
            schema, base, hoist = v["OBJECT_ARRAYS"][key]
            pool = doc["arrays_internal"][key]
            ids = pool["slot_ids"]
            result[f"pool/{number}"] = struct.pack(
                f"<{5 + len(ids)}I", pool["free_list_head"], len(ids),
                pool["size"], pool["next_key"], pool["max_size"], *ids)
            records = sections[key]
        elif kind == "packets":
            schema, base = v["SEED_PACKET_SCHEMA"], True
            records = sections[key]
        else:
            schema, base = v["SINGLETON_CHUNKS"][key]
            records = [sections[key]]
        for index, record in enumerate(records):
            values = v["merge_tiers"](record)
            parts = []
            if base:
                obj = dict(values["gameobject"])
                if hoist:
                    obj["row"] = values["row"]
                for field in ("x", "y", "width", "height", "visible", "row", "render_order"):
                    parts.append(struct.pack("<?" if field == "visible" else "<i", obj[field]))
            for field, fmt, arg, _, _ in schema:
                writer = v["BinaryWriter"]()
                v["write_schema_field"](fmt, arg, values[field], writer, field)
                parts.append(writer.get_bytes())
            for offset, part in enumerate(parts):
                result[f"{number}/{index}/{offset}"] = part
    return result


def compare_extra(directory, user, v4):
    for path in sorted((SAMPLES.parent / "Additional").glob("*")):
        if path.suffix not in (".dat", ".v4"):
            continue
        raw = path.read_bytes()
        if path.name == "users.dat":
            expected = user["write_index"](user["parse_index"](raw))
        elif path.suffix == ".dat":
            expected = user["write_details"](user["parse_details"](raw))
        else:
            doc = v4["parse_save_file"](raw)
            actual = json.loads((directory / ("fields-" + path.name)).read_bytes())
            require(level_values(v4, doc) == {k: base64.b64decode(v) for k, v in actual.items()}, path.name)
            s = doc["sections"]
            if path.name == "game1_3.v4":
                for packet in s["seed_packets"]:
                    if packet["refreshing"]:
                        packet["refresh_counter"] = packet["refresh_time"]
            if path.name == "game2_23.v4":
                for z in s["zombies"]:
                    z["advanced"].update(phase_counter=45, summon_counter=45)
            if path.name == "game2_35.v4":
                s["zombies"][0]["advanced"].update(phase_counter=75, boss_head_counter=75)
            if path.name == "game2_27.v4":
                stripped = (directory / "stripped.v4").read_bytes()
                bare = v4["parse_save_file"](stripped)
                changed = 0
                for old, new in zip(s["zombies"], bare["sections"]["zombies"], strict=True):
                    if old != new:
                        require(old["zombie_type"] in ("ZOMBIE_PAIL", "ZOMBIE_TRAFFIC_CONE", "ZOMBIE_FOOTBALL")
                                and old["helm_health"] > 0 and new == dict(old, helm_type="HELMTYPE_NONE",
                                                                         helm_health=0), "drop helmet")
                        changed += 1
                require(changed == 8 and v4["write_save_file"](bare, []) == stripped, "helmet batch")
                for plant in s["plants"]:
                    if plant["state"] == "STATE_MAGNETSHROOM_CHARGING":
                        plant["advanced"]["state_countdown"] = 100
                next(a for a in s["plants"] if a["seed_type"] == "SEED_MELONPULT"
                     and not a["advanced"]["shooting_counter"])["advanced"]["launch_counter"] = 77
                for maximum in (370, 1100):
                    data = (directory / f"effects-{maximum}.v4").read_bytes()
                    loaded = v4["parse_save_file"](data)
                    z = next(z for z in loaded["sections"]["zombies"] if z["mind_controlled"])
                    require((z["helm_max_health"], z["helm_health"], z["buttered_counter"],
                             z["chilled_counter"], z["ice_trap_counter"]) == (maximum, 1, 400, 1900, 300),
                            "helmet and statuses")
                    require(v4["write_save_file"](loaded, []) == data, "animation preservation")
            for zombie in s["zombies"]:
                if zombie["helm_health"] > 0:
                    zombie["helm_health"] -= 1
            if path.name in ("game1_3.v4", "game2_27.v4"):
                roof = path.name == "game2_27.v4"
                seed = "SEED_MELONPULT" if roof else "SEED_SUNFLOWER"
                obj = next(a for a in s["plants"] if a["seed_type"] == seed
                           and a["row"] == 0 and a["col"] == int(roof))
                obj["row"], obj["col"] = (1, 3) if roof else (5, 1)
                obj["advanced"]["start_row"] = obj["row"]
                if roof:
                    obj["advanced"]["gameobject"].update(x=280, y=195, render_order=312525)
                else:
                    obj["advanced"]["gameobject"].update(x=120, y=505, render_order=352685)
            expected = v4["write_save_file"](doc, [])
        require(expected == (directory / ("extra-" + path.name)).read_bytes(), path.name)
        print(f"Additional {path.name} OK")


def football_layers(v4, raw):
    pool = v4["parse_tlv_fields"](v4["parse_tlv_fields"](raw[24:])[11][4:])[1]
    offset = 20
    for _ in range(struct.unpack_from("<I", pool, 4)[0]):
        key, size = struct.unpack_from("<II", pool, offset)
        offset += 8
        if key >> 16:
            body = v4["parse_tlv_fields"](pool[offset:offset + size])[1]
            if struct.unpack_from("<ii", body) == (29, 29):
                yield tuple(struct.unpack_from("<ii", body, 136 + track * 84 + 56) for track in (16, 22))
        offset += size


def compare_expanded(directory, user, v4):
    if not (SAMPLES.parent / "Expanded").is_dir():
        print("Expanded private fixtures not installed, skipping")
        return
    for path in sorted((SAMPLES.parent / "Expanded").glob("*")):
        if path.suffix not in (".dat", ".v4"):
            continue
        raw = path.read_bytes()
        edited = (directory / ("expanded-" + path.name)).read_bytes()
        if path.suffix == ".dat":
            kind = "index" if path.name == "users.dat" else "details"
            expected = user["write_" + kind](user["parse_" + kind](raw))
        else:
            doc = v4["parse_save_file"](raw)
            fields = json.loads((directory / ("expanded-fields-" + path.name)).read_bytes())
            require(level_values(v4, doc) == {k: base64.b64decode(n) for k, n in fields.items()}, path.name)
            zombies = doc["sections"]["zombies"]
            if path.name in ("game2_17.v4", "game2_20.v4", "game2_21.v4"):
                doc["sections"]["board"]["zombie_countdown"] = 6
            if path.name == "game2_60.v4":
                for item in doc["sections"]["grid_items"]:
                    if item["scary_pot_type"] == "SCARYPOT_SEED":
                        item["seed_type"] = "SEED_SQUASH"
                    elif item["scary_pot_type"] == "SCARYPOT_ZOMBIE":
                        item["zombie_type"] = "ZOMBIE_PAIL"
                    else:
                        item["sun_count"] = 3
            if path.name == "game2_27.v4":
                removed = (directory / "football-off.v4").read_bytes()
                bare = v4["parse_save_file"](removed)
                require(list(football_layers(v4, removed)) == [((879, 0), (879, -1))] * 2, "football hidden")
                require(list(football_layers(v4, edited)) == [((879, -1), (280, 0))] * 2, "football damaged")
                for z, off in zip(zombies, bare["sections"]["zombies"], strict=True):
                    if z["zombie_type"] == "ZOMBIE_FOOTBALL":
                        require(off == dict(z, helm_type="HELMTYPE_NONE", helm_health=0), "football removal")
                        z["helm_health"] = 600
                    else:
                        require(off == z, "other gear")
                loaded = v4["parse_save_file"](edited)
                require(loaded["sections"]["zombies"] == zombies, "football durability")
                doc = loaded
            elif path.name == "game2_32.v4":
                for z in zombies:
                    z["advanced"]["phase_counter"] = 36
            elif path.name == "game2_70.v4":
                for coin in doc["sections"]["coins"]:
                    coin["disappear_counter"] = 0
                for z in zombies:
                    if z["zombie_type"] == "ZOMBIE_BUNGEE":
                        z["advanced"]["phase_counter"] = 65
                    elif z["zombie_type"] == "ZOMBIE_DIGGER":
                        z["helm_health"] = 90
            elif path.name == "game2_17.v4":
                next(z for z in zombies if z["zombie_type"] == "ZOMBIE_NEWSPAPER")["shield_health"] = 110
            expected = v4["write_save_file"](doc, [])
        require(expected == edited, "expanded " + path.name)
    print("Expanded samples and linked equipment OK")


def compare(directory):
    lock = dict(line.split("=", 1) for line in (ROOT / "Tools/upstream.lock").read_text().splitlines())
    user = converter("user", lock["user_converter_revision"])
    v4 = converter("v4", lock["revision"])
    compare_extra(directory, user, v4)
    compare_expanded(directory, user, v4)
    index = user["parse_index"]((SAMPLES / "users.dat").read_bytes())
    require(user["write_index"](index) == (directory / "users.dat").read_bytes(), "index")
    original = user["parse_details"]((SAMPLES / "user1.dat").read_bytes())
    tree = user["parse_details"]((directory / "tree.dat").read_bytes())
    require(tree["purchases"].get(user["STORE_ITEM"][10], 0) == 0 and
            tree["purchases"][user["STORE_ITEM"][27]] == 1 and
            tree["challenge_records"][user["GAME_MODE"][50]] == 1000, "tree and marigold")
    require(user["write_details"](original) == (directory / "decoded-user1.dat").read_bytes(), "profile")
    original["values"]["coins"] = 12346 if original["values"]["coins"] == 12345 else 12345
    edited = (directory / "user1.dat").read_bytes()
    require(user["parse_details"](edited) == original, "coin reload")
    require(user["write_details"](original) == edited, "coin bytes")
    print("Index, profile and coin edit OK")
    snail_data = (directory / "snail.dat").read_bytes()
    snail = user["parse_details"](snail_data)
    require(snail["purchases"][user["STORE_ITEM"][20]] == 1700000001, "snail purchase")
    require(snail["values"]["last_stinky_chocolate_time"] == 1700000001 and
            snail["values"]["has_woken_stinky"] == snail["values"]["has_seen_stinky"] == 1, "snail state")
    require(user["write_details"](snail) == snail_data, "snail bytes")
    print("Stinky ownership, timers and interaction flags OK")
    data = (directory / "profile-edits.dat").read_bytes()
    profile = user["parse_details"](data)
    values = profile["values"]
    require((values["level"], values["finished_adventure"]) == (42, 2), "progress")
    for slot in [*range(9), 13, 16, 17, 18, 19, 22, 23, 25, 29, 21, 14, 15, 26, 28]:
        expected = 3 if slot == 21 else 1006 if slot in (14, 15, 26, 28) else 1
        require(profile["purchases"][user["STORE_ITEM"][slot]] == expected, "shop")
    for mode in [*range(1, 36), *range(51, 71)]:
        score = 5 if mode <= 5 else 10 if mode <= 10 else 17 if mode <= 15 or mode in (60, 70) else 1
        require(profile["challenge_records"][user["GAME_MODE"][mode]] == score, "challenge")
    require(profile["achievements"] == user["ACHIEVEMENTS"], "achievements")
    pots = profile["potted_plants"]
    require(len(pots) == len(original["potted_plants"]) + 1, "pot count")
    require(all(p["plant_age"] == user["POTTED_PLANT_AGE"][3] for p in pots), "growth")
    pot = pots[-1]
    require(pot["which_zen_garden"] == user["GARDEN_TYPE"][1] and pot["seed_type"] == user["SEED_TYPE"][8]
            and pot["facing"] == user["FACING_DIRECTION"][1] and pot["last_watered_time"] == 1700000000
            and pot["last_need_fulfilled_time"] > 0, "pot transfer")
    require(user["write_details"](profile) == data, "profile edit bytes")
    print("Progress, store, challenges, achievements, growth, garden transfers and profile bytes OK")
    for mode in (1, 26, 70):
        name = f"game1_{mode}.v4"
        modified = v4["parse_save_file"]((SAMPLES / name).read_bytes())
        sections = modified["sections"]

        def update(record, **changes):
            for key, value in changes.items():
                target = record if key in record else record["advanced"]
                require(key in target, key)
                target[key] = value

        update(sections["board"], plants_eaten=4, plants_shoveled=8)
        if mode == 1:
            update(sections["board"], sun_countdown=200, num_suns_fallen=18)
            obj = sections["plants"][0]
            update(obj, row=1, col=5, start_row=1, launch_counter=80)
            update(obj["advanced"]["gameobject"], x=440, y=180, render_order=312365)
        elif mode == 26:
            obj = sections["zombies"][0]
            update(obj, row=2, pos_x=600.0, pos_y=250.0, groan_counter=100)
            update(obj["advanced"]["gameobject"], x=600, y=250, render_order=323004)
        else:
            update(sections["grid_items"][0], grid_item_counter=12)
        changed = (directory / ("edit-" + name)).read_bytes()
        require(v4["write_save_file"](modified, []) == changed, f"{name} level edits")
        require(v4["write_save_file"](v4["parse_save_file"](changed), []) == changed, "level reload")
        print(f"{name}: counters and object changes match byte for byte")
        doc = v4["parse_save_file"]((SAMPLES / name).read_bytes())
        expected = level_values(v4, doc)
        actual = json.loads((directory / ("decoded-" + name)).read_bytes())
        require(expected.keys() == actual.keys(), f"{name} field set")
        for key, data in expected.items():
            require(data == base64.b64decode(actual[key]), f"{name} {key}")
        board = doc["sections"]["board"]
        board["sun_money"] = 988 if board["sun_money"] == 987 else 987
        edited = (directory / name).read_bytes()
        require(v4["parse_save_file"](edited)["sections"]["board"]["sun_money"] == board["sun_money"],
                f"{name} sun reload")
        require(v4["write_save_file"](doc, []) == edited, f"{name} sun bytes")
        extended = (directory / ("extended-" + name)).read_bytes()
        require(extended == edited + bytes.fromhex("deadbeef"), "Swift suffix")
        require(v4["write_save_file"](v4["parse_save_file"](extended), []) == edited,
                "Python suffix behavior changed")
        group, key = ("zombies", "body_health") if mode == 26 else ("plants", "plant_health")
        actor = doc["sections"][group][0]
        fields = actor if key in actor else actor["advanced"]
        fields[key] = 2 if fields[key] == 1 else 1
        actor_bytes = (directory / ("actor-" + name)).read_bytes()
        loaded = v4["parse_save_file"](actor_bytes)["sections"][group][0]
        require(v4["merge_tiers"](loaded)[key] == fields[key], "health reload")
        require(v4["write_save_file"](doc, []) == actor_bytes, "health bytes")
        print(f"{name}: {len(expected)} decoded values/groups, sun, health and suffix OK")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir=SAMPLES) as temp:
        subprocess.run(["swift", "test", "--filter", "realRoundTrip"], check=True,
                       cwd=ROOT / "SaveCore", env={**os.environ, "SAVECORE_COMPARISON": temp})
        compare(Path(temp))
