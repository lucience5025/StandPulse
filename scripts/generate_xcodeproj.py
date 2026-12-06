#!/usr/bin/env python3
"""Generate a clean, ready-to-open StandPulse.xcodeproj matching project.yml."""

import hashlib
import os
from pathlib import Path


def make_id(key: str) -> str:
    return hashlib.sha1(key.encode("utf-8")).hexdigest()[:24].upper()


def q(s: str) -> str:
    """Quote an OpenStep plist string if needed."""
    escaped = s.replace("\\", "\\\\").replace('"', '\\"')
    if s == "" or any(ch in s for ch in ' /-+@$&*()[]{}=;:,<>?!\'\"'):
        return f'"{escaped}"'
    return escaped


def file_type_for(path: Path) -> str:
    name = path.name
    if name.endswith(".swift"):
        return "sourcecode.swift"
    if name.endswith(".wav"):
        return "audio.wav"
    if name.endswith(".plist"):
        return "text.plist.xml"
    if name.endswith(".entitlements"):
        return "text.plist.entitlements"
    if name.endswith(".xcassets"):
        return "folder.assetcatalog"
    return "text"


def collect_group_tree(root: Path, rel_dir: Path):
    """Collect files & nested directories under rel_dir, stopping at .xcassets bundles."""
    full_dir = root / rel_dir
    files = []
    subdirs = []
    for entry in sorted(full_dir.iterdir(), key=lambda p: (not p.is_dir(), p.name.lower())):
        if entry.name.startswith("."):
            continue
        rel = rel_dir / entry.name
        if entry.is_dir():
            if entry.name.endswith(".xcassets"):
                files.append(rel)
            else:
                subdirs.append(collect_group_tree(root, rel))
        else:
            files.append(rel)
    return {"rel": rel_dir, "name": rel_dir.name, "files": files, "subdirs": subdirs}


def flatten_files(node):
    out = list(node["files"])
    for sub in node["subdirs"]:
        out.extend(flatten_files(sub))
    return out


def generate_pbxproj(project_root: Path) -> str:
    top_dirs = ["Shared", "StandPulseiOS", "StandPulseWatch", "StandPulseWatchWidgets", "StandPulseTests"]
    trees = {d: collect_group_tree(project_root, Path(d)) for d in top_dirs}

    file_refs = {}  # id -> (path_str, name, file_type, source_tree)
    build_files = []  # (bf_id, file_ref_id, comment, settings_str)
    groups = {}  # id -> (name, path_or_none, children_ids_with_comments)

    def register_file_ref(rel_path: Path):
        rel_str = rel_path.as_posix()
        fid = make_id(f"fileref:{rel_str}")
        ftype = file_type_for(rel_path)
        file_refs[fid] = (rel_path.name, rel_path.name, ftype, "<group>")
        return fid

    def build_group_nodes(node):
        rel_str = node["rel"].as_posix()
        gid = make_id(f"group:{rel_str}")
        children = []
        for sub in node["subdirs"]:
            sub_gid = build_group_nodes(sub)
            children.append((sub_gid, sub["name"]))
        for f in node["files"]:
            fid = register_file_ref(f)
            children.append((fid, f.name))
        groups[gid] = (node["name"], node["name"], children)
        return gid

    top_group_ids = [(build_group_nodes(trees[d]), d) for d in top_dirs]

    # Product references
    prod_ios_id = make_id("product:StandPulse.app")
    prod_watch_id = make_id("product:StandPulseWatchApp.app")
    prod_widget_id = make_id("product:StandPulseWatchWidgets.appex")
    prod_tests_id = make_id("product:StandPulseTests.xctest")

    file_refs[prod_ios_id] = ("StandPulse.app", None, "wrapper.application", "BUILT_PRODUCTS_DIR")
    file_refs[prod_watch_id] = ("StandPulseWatchApp.app", None, "wrapper.application", "BUILT_PRODUCTS_DIR")
    file_refs[prod_widget_id] = ("StandPulseWatchWidgets.appex", None, "wrapper.app-extension", "BUILT_PRODUCTS_DIR")
    file_refs[prod_tests_id] = ("StandPulseTests.xctest", None, "wrapper.cfbundle", "BUILT_PRODUCTS_DIR")

    products_group_id = make_id("group:Products")
    groups[products_group_id] = (
        "Products",
        None,
        [
            (prod_ios_id, "StandPulse.app"),
            (prod_watch_id, "StandPulseWatchApp.app"),
            (prod_widget_id, "StandPulseWatchWidgets.appex"),
            (prod_tests_id, "StandPulseTests.xctest"),
        ],
    )

    # SDK Frameworks for WidgetKit
    fw_widgetkit_id = make_id("sdk:WidgetKit.framework")
    fw_swiftui_id = make_id("sdk:SwiftUI.framework")
    file_refs[fw_widgetkit_id] = (
        "System/Library/Frameworks/WidgetKit.framework",
        "WidgetKit.framework",
        "wrapper.framework",
        "SDKROOT",
    )
    file_refs[fw_swiftui_id] = (
        "System/Library/Frameworks/SwiftUI.framework",
        "SwiftUI.framework",
        "wrapper.framework",
        "SDKROOT",
    )
    frameworks_group_id = make_id("group:Frameworks")
    groups[frameworks_group_id] = (
        "Frameworks",
        None,
        [
            (fw_widgetkit_id, "WidgetKit.framework"),
            (fw_swiftui_id, "SwiftUI.framework"),
        ],
    )

    # Root mainGroup
    main_group_id = make_id("group:__main__")
    groups[main_group_id] = (
        None,
        None,
        top_group_ids + [(frameworks_group_id, "Frameworks"), (products_group_id, "Products")],
    )

    # Collect target files
    shared_swift = [f for f in flatten_files(trees["Shared"]) if f.suffix == ".swift"]
    ios_swift = [f for f in flatten_files(trees["StandPulseiOS"]) if f.suffix == ".swift"]
    ios_res = [f for f in flatten_files(trees["StandPulseiOS"]) if f.suffix in (".wav", ".xcassets")]
    watch_swift = [f for f in flatten_files(trees["StandPulseWatch"]) if f.suffix == ".swift"]
    watch_res = [f for f in flatten_files(trees["StandPulseWatch"]) if f.suffix in (".wav", ".xcassets")]
    widget_swift = [f for f in flatten_files(trees["StandPulseWatchWidgets"]) if f.suffix == ".swift"]
    widget_res = [f for f in flatten_files(trees["StandPulseWatchWidgets"]) if f.suffix in (".wav", ".xcassets")]
    tests_swift = [f for f in flatten_files(trees["StandPulseTests"]) if f.suffix == ".swift"]

    def add_build_file(target_key: str, phase_key: str, file_ref_id: str, label: str, settings: str = ""):
        bf_id = make_id(f"bf:{target_key}:{phase_key}:{file_ref_id}")
        build_files.append((bf_id, file_ref_id, f"{label} in {phase_key}", settings))
        return bf_id

    # Build phases per target
    ios_sources = [add_build_file("StandPulse", "Sources", make_id(f"fileref:{f.as_posix()}"), f.name) for f in (shared_swift + ios_swift)]
    ios_resources = [add_build_file("StandPulse", "Resources", make_id(f"fileref:{f.as_posix()}"), f.name) for f in ios_res]
    ios_embed_watch = [
        add_build_file(
            "StandPulse",
            "Embed Watch Content",
            prod_watch_id,
            "StandPulseWatchApp.app",
            "ATTRIBUTES = (RemoveHeadersOnCopy, );",
        )
    ]

    watch_sources = [add_build_file("StandPulseWatchApp", "Sources", make_id(f"fileref:{f.as_posix()}"), f.name) for f in (shared_swift + watch_swift)]
    watch_resources = [add_build_file("StandPulseWatchApp", "Resources", make_id(f"fileref:{f.as_posix()}"), f.name) for f in watch_res]
    watch_embed_widgets = [
        add_build_file(
            "StandPulseWatchApp",
            "Embed Foundation Extensions",
            prod_widget_id,
            "StandPulseWatchWidgets.appex",
            "ATTRIBUTES = (RemoveHeadersOnCopy, );",
        )
    ]

    widget_sources = [add_build_file("StandPulseWatchWidgets", "Sources", make_id(f"fileref:{f.as_posix()}"), f.name) for f in (shared_swift + widget_swift)]
    widget_resources = [add_build_file("StandPulseWatchWidgets", "Resources", make_id(f"fileref:{f.as_posix()}"), f.name) for f in widget_res]
    widget_frameworks = [
        add_build_file("StandPulseWatchWidgets", "Frameworks", fw_widgetkit_id, "WidgetKit.framework"),
        add_build_file("StandPulseWatchWidgets", "Frameworks", fw_swiftui_id, "SwiftUI.framework"),
    ]

    tests_sources = [add_build_file("StandPulseTests", "Sources", make_id(f"fileref:{f.as_posix()}"), f.name) for f in tests_swift]

    # Target & phase IDs
    t_ios_id = make_id("target:StandPulse")
    t_watch_id = make_id("target:StandPulseWatchApp")
    t_widget_id = make_id("target:StandPulseWatchWidgets")
    t_tests_id = make_id("target:StandPulseTests")

    p_ios_src = make_id("phase:StandPulse:Sources")
    p_ios_fw = make_id("phase:StandPulse:Frameworks")
    p_ios_res = make_id("phase:StandPulse:Resources")
    p_ios_embed = make_id("phase:StandPulse:EmbedWatch")

    p_watch_src = make_id("phase:StandPulseWatchApp:Sources")
    p_watch_fw = make_id("phase:StandPulseWatchApp:Frameworks")
    p_watch_res = make_id("phase:StandPulseWatchApp:Resources")
    p_watch_embed = make_id("phase:StandPulseWatchApp:EmbedWidgets")

    p_widget_src = make_id("phase:StandPulseWatchWidgets:Sources")
    p_widget_fw = make_id("phase:StandPulseWatchWidgets:Frameworks")
    p_widget_res = make_id("phase:StandPulseWatchWidgets:Resources")

    p_tests_src = make_id("phase:StandPulseTests:Sources")
    p_tests_fw = make_id("phase:StandPulseTests:Frameworks")

    # Dependencies & Proxies
    proj_id = make_id("project:StandPulse")
    proxy_watch_id = make_id("proxy:StandPulseWatchApp")
    dep_watch_id = make_id("dep:StandPulse->StandPulseWatchApp")

    proxy_widget_id = make_id("proxy:StandPulseWatchWidgets")
    dep_widget_id = make_id("dep:StandPulseWatchApp->StandPulseWatchWidgets")

    proxy_ios_id = make_id("proxy:StandPulse")
    dep_ios_id = make_id("dep:StandPulseTests->StandPulse")

    # Config lists & configs
    cfg_proj_list = make_id("cfglist:project")
    cfg_proj_dbg = make_id("cfg:project:Debug")
    cfg_proj_rel = make_id("cfg:project:Release")

    cfg_ios_list = make_id("cfglist:StandPulse")
    cfg_ios_dbg = make_id("cfg:StandPulse:Debug")
    cfg_ios_rel = make_id("cfg:StandPulse:Release")

    cfg_watch_list = make_id("cfglist:StandPulseWatchApp")
    cfg_watch_dbg = make_id("cfg:StandPulseWatchApp:Debug")
    cfg_watch_rel = make_id("cfg:StandPulseWatchApp:Release")

    cfg_widget_list = make_id("cfglist:StandPulseWatchWidgets")
    cfg_widget_dbg = make_id("cfg:StandPulseWatchWidgets:Debug")
    cfg_widget_rel = make_id("cfg:StandPulseWatchWidgets:Release")

    cfg_tests_list = make_id("cfglist:StandPulseTests")
    cfg_tests_dbg = make_id("cfg:StandPulseTests:Debug")
    cfg_tests_rel = make_id("cfg:StandPulseTests:Release")

    lines = ["// !$*UTF8*$!", "{", "\tarchiveVersion = 1;", "\tclasses = {", "\t};", "\tobjectVersion = 56;", "\tobjects = {"]

    # PBXBuildFile
    lines.append("\n/* Begin PBXBuildFile section */")
    for bf_id, fref_id, comment, settings in build_files:
        extra = f" settings = {{{settings} }};" if settings else ""
        lines.append(f"\t\t{bf_id} /* {comment} */ = {{isa = PBXBuildFile; fileRef = {fref_id};{extra} }};")
    lines.append("/* End PBXBuildFile section */")

    # PBXContainerItemProxy
    lines.append("\n/* Begin PBXContainerItemProxy section */")
    for pid, tid, pname in [
        (proxy_watch_id, t_watch_id, "StandPulseWatchApp"),
        (proxy_widget_id, t_widget_id, "StandPulseWatchWidgets"),
        (proxy_ios_id, t_ios_id, "StandPulse"),
    ]:
        lines.extend([
            f"\t\t{pid} /* PBXContainerItemProxy */ = {{",
            "\t\t\tisa = PBXContainerItemProxy;",
            f"\t\t\tcontainerPortal = {proj_id} /* Project object */;",
            "\t\t\tproxyType = 1;",
            f"\t\t\tremoteGlobalIDString = {tid};",
            f"\t\t\tremoteInfo = {q(pname)};",
            "\t\t};",
        ])
    lines.append("/* End PBXContainerItemProxy section */")

    # PBXCopyFilesBuildPhase
    lines.append("\n/* Begin PBXCopyFilesBuildPhase section */")
    lines.extend([
        f"\t\t{p_ios_embed} /* Embed Watch Content */ = {{",
        "\t\t\tisa = PBXCopyFilesBuildPhase;",
        "\t\t\tbuildActionMask = 2147483647;",
        '\t\t\tdstPath = "$(CONTENTS_FOLDER_PATH)/Watch";',
        "\t\t\tdstSubfolderSpec = 16;",
        "\t\t\tfiles = (",
        *(f"\t\t\t\t{bf_id} /* StandPulseWatchApp.app in Embed Watch Content */," for bf_id in ios_embed_watch),
        "\t\t\t);",
        '\t\t\tname = "Embed Watch Content";',
        "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
        "\t\t};",
        f"\t\t{p_watch_embed} /* Embed Foundation Extensions */ = {{",
        "\t\t\tisa = PBXCopyFilesBuildPhase;",
        "\t\t\tbuildActionMask = 2147483647;",
        '\t\t\tdstPath = "";',
        "\t\t\tdstSubfolderSpec = 13;",
        "\t\t\tfiles = (",
        *(f"\t\t\t\t{bf_id} /* StandPulseWatchWidgets.appex in Embed Foundation Extensions */," for bf_id in watch_embed_widgets),
        "\t\t\t);",
        '\t\t\tname = "Embed Foundation Extensions";',
        "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
        "\t\t};",
    ])
    lines.append("/* End PBXCopyFilesBuildPhase section */")

    # PBXFileReference
    lines.append("\n/* Begin PBXFileReference section */")
    for fid, (fpath, fname, ftype, stree) in sorted(file_refs.items(), key=lambda x: x[1][0].lower()):
        parts = ["isa = PBXFileReference"]
        if stree == "BUILT_PRODUCTS_DIR":
            parts.append("explicitFileType = " + q(ftype))
            parts.append("includeInIndex = 0")
            parts.append("path = " + q(fpath))
        else:
            parts.append("lastKnownFileType = " + q(ftype))
            if fname and fname != fpath:
                parts.append("name = " + q(fname))
            parts.append("path = " + q(fpath))
        parts.append("sourceTree = " + q(stree))
        label = fname or fpath
        lines.append(f"\t\t{fid} /* {label} */ = {{" + "; ".join(parts) + "; };")
    lines.append("/* End PBXFileReference section */")

    # PBXFrameworksBuildPhase
    lines.append("\n/* Begin PBXFrameworksBuildPhase section */")
    for pid, fws in [(p_ios_fw, []), (p_watch_fw, []), (p_widget_fw, widget_frameworks), (p_tests_fw, [])]:
        lines.extend([
            f"\t\t{pid} /* Frameworks */ = {{",
            "\t\t\tisa = PBXFrameworksBuildPhase;",
            "\t\t\tbuildActionMask = 2147483647;",
            "\t\t\tfiles = (",
            *(f"\t\t\t\t{bf_id}," for bf_id in fws),
            "\t\t\t);",
            "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
            "\t\t};",
        ])
    lines.append("/* End PBXFrameworksBuildPhase section */")

    # PBXGroup
    lines.append("\n/* Begin PBXGroup section */")
    for gid, (gname, gpath, children) in groups.items():
        comment = gname or "MainGroup"
        lines.append(f"\t\t{gid} /* {comment} */ = {{")
        lines.append("\t\t\tisa = PBXGroup;")
        lines.append("\t\t\tchildren = (")
        for cid, clabel in children:
            lines.append(f"\t\t\t\t{cid} /* {clabel} */,")
        lines.append("\t\t\t);")
        if gname and gname in ("Products", "Frameworks"):
            lines.append(f"\t\t\tname = {q(gname)};")
        elif gpath:
            lines.append(f"\t\t\tpath = {q(gpath)};")
        lines.append('\t\t\tsourceTree = "<group>";')
        lines.append("\t\t};")
    lines.append("/* End PBXGroup section */")

    # PBXNativeTarget
    lines.append("\n/* Begin PBXNativeTarget section */")
    targets_spec = [
        (t_ios_id, "StandPulse", cfg_ios_list, [p_ios_src, p_ios_fw, p_ios_res, p_ios_embed], [dep_watch_id], prod_ios_id, "com.apple.product-type.application"),
        (t_watch_id, "StandPulseWatchApp", cfg_watch_list, [p_watch_src, p_watch_fw, p_watch_res, p_watch_embed], [dep_widget_id], prod_watch_id, "com.apple.product-type.application"),
        (t_widget_id, "StandPulseWatchWidgets", cfg_widget_list, [p_widget_src, p_widget_fw, p_widget_res], [], prod_widget_id, "com.apple.product-type.app-extension"),
        (t_tests_id, "StandPulseTests", cfg_tests_list, [p_tests_src, p_tests_fw], [dep_ios_id], prod_tests_id, "com.apple.product-type.bundle.unit-test"),
    ]
    for tid, tname, clist, phases, deps, prod_ref, ptype in targets_spec:
        lines.extend([
            f"\t\t{tid} /* {tname} */ = {{",
            "\t\t\tisa = PBXNativeTarget;",
            f"\t\t\tbuildConfigurationList = {clist};",
            "\t\t\tbuildPhases = (",
            *(f"\t\t\t\t{ph}," for ph in phases),
            "\t\t\t);",
            "\t\t\tbuildRules = (",
            "\t\t\t);",
            "\t\t\tdependencies = (",
            *(f"\t\t\t\t{dp}," for dp in deps),
            "\t\t\t);",
            f"\t\t\tname = {q(tname)};",
            f"\t\t\tproductName = {q(tname)};",
            f"\t\t\tproductReference = {prod_ref};",
            f"\t\t\tproductType = {q(ptype)};",
            "\t\t};",
        ])
    lines.append("/* End PBXNativeTarget section */")

    # PBXProject
    lines.append("\n/* Begin PBXProject section */")
    lines.extend([
        f"\t\t{proj_id} /* Project object */ = {{",
        "\t\t\tisa = PBXProject;",
        "\t\t\tattributes = {",
        "\t\t\t\tBuildIndependentTargetsInParallel = 1;",
        "\t\t\t\tLastSwiftUpdateCheck = 1600;",
        "\t\t\t\tLastUpgradeCheck = 1600;",
        "\t\t\t\tTargetAttributes = {",
        f"\t\t\t\t\t{t_tests_id} = {{",
        f"\t\t\t\t\t\tTestTargetID = {t_ios_id};",
        "\t\t\t\t\t};",
        "\t\t\t\t};",
        "\t\t\t};",
        f"\t\t\tbuildConfigurationList = {cfg_proj_list};",
        '\t\t\tcompatibilityVersion = "Xcode 14.0";',
        "\t\t\tdevelopmentRegion = en;",
        "\t\t\thasScannedForEncodings = 0;",
        "\t\t\tknownRegions = (",
        "\t\t\t\ten,",
        "\t\t\t\tBase,",
        "\t\t\t);",
        f"\t\t\tmainGroup = {main_group_id};",
        f"\t\t\tproductRefGroup = {products_group_id} /* Products */;",
        '\t\t\tprojectDirPath = "";',
        '\t\t\tprojectRoot = "";',
        "\t\t\ttargets = (",
        f"\t\t\t\t{t_ios_id} /* StandPulse */,",
        f"\t\t\t\t{t_watch_id} /* StandPulseWatchApp */,",
        f"\t\t\t\t{t_widget_id} /* StandPulseWatchWidgets */,",
        f"\t\t\t\t{t_tests_id} /* StandPulseTests */,",
        "\t\t\t);",
        "\t\t};",
    ])
    lines.append("/* End PBXProject section */")

    # PBXResourcesBuildPhase
    lines.append("\n/* Begin PBXResourcesBuildPhase section */")
    for pid, res_files in [(p_ios_res, ios_resources), (p_watch_res, watch_resources), (p_widget_res, widget_resources)]:
        lines.extend([
            f"\t\t{pid} /* Resources */ = {{",
            "\t\t\tisa = PBXResourcesBuildPhase;",
            "\t\t\tbuildActionMask = 2147483647;",
            "\t\t\tfiles = (",
            *(f"\t\t\t\t{bf_id}," for bf_id in res_files),
            "\t\t\t);",
            "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
            "\t\t};",
        ])
    lines.append("/* End PBXResourcesBuildPhase section */")

    # PBXSourcesBuildPhase
    lines.append("\n/* Begin PBXSourcesBuildPhase section */")
    for pid, src_files in [
        (p_ios_src, ios_sources),
        (p_watch_src, watch_sources),
        (p_widget_src, widget_sources),
        (p_tests_src, tests_sources),
    ]:
        lines.extend([
            f"\t\t{pid} /* Sources */ = {{",
            "\t\t\tisa = PBXSourcesBuildPhase;",
            "\t\t\tbuildActionMask = 2147483647;",
            "\t\t\tfiles = (",
            *(f"\t\t\t\t{bf_id}," for bf_id in src_files),
            "\t\t\t);",
            "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
            "\t\t};",
        ])
    lines.append("/* End PBXSourcesBuildPhase section */")

    # PBXTargetDependency
    lines.append("\n/* Begin PBXTargetDependency section */")
    for did, tid, pid, name in [
        (dep_watch_id, t_watch_id, proxy_watch_id, "StandPulseWatchApp"),
        (dep_widget_id, t_widget_id, proxy_widget_id, "StandPulseWatchWidgets"),
        (dep_ios_id, t_ios_id, proxy_ios_id, "StandPulse"),
    ]:
        lines.extend([
            f"\t\t{did} /* PBXTargetDependency */ = {{",
            "\t\t\tisa = PBXTargetDependency;",
            f"\t\t\ttarget = {tid} /* {name} */;",
            f"\t\t\ttargetProxy = {pid} /* PBXContainerItemProxy */;",
            "\t\t};",
        ])
    lines.append("/* End PBXTargetDependency section */")

    # Build configurations
    def emit_cfg(cid: str, cname: str, settings: dict):
        out = [f"\t\t{cid} /* {cname} */ = {{", "\t\t\tisa = XCBuildConfiguration;", "\t\t\tbuildSettings = {"]
        for k, v in sorted(settings.items()):
            if isinstance(v, list):
                out.append(f"\t\t\t\t{k} = (")
                for item in v:
                    out.append(f"\t\t\t\t\t{q(item)},")
                out.append("\t\t\t\t);")
            else:
                out.append(f"\t\t\t\t{k} = {q(str(v))};")
        out.extend(["\t\t\t};", f"\t\t\tname = {q(cname)};", "\t\t};"])
        return out

    proj_common = {
        "ALWAYS_SEARCH_USER_PATHS": "NO",
        "CLANG_ENABLE_MODULES": "YES",
        "CLANG_ENABLE_OBJC_ARC": "YES",
        "CURRENT_PROJECT_VERSION": "1",
        "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
        "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
        "MARKETING_VERSION": "1.0",
        "SWIFT_VERSION": "5.0",
        "WATCHOS_DEPLOYMENT_TARGET": "10.0",
    }
    proj_debug = dict(proj_common, **{
        "DEBUG_INFORMATION_FORMAT": "dwarf",
        "ENABLE_TESTABILITY": "YES",
        "GCC_OPTIMIZATION_LEVEL": "0",
        "ONLY_ACTIVE_ARCH": "YES",
        "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG",
        "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
    })
    proj_release = dict(proj_common, **{
        "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym",
        "ENABLE_NS_ASSERTIONS": "NO",
        "SWIFT_COMPILATION_MODE": "wholemodule",
        "VALIDATE_PRODUCT": "YES",
    })

    ios_settings = {
        "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
        "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
        "CODE_SIGN_ENTITLEMENTS": "StandPulseiOS/StandPulseiOS.entitlements",
        "INFOPLIST_FILE": "StandPulseiOS/Info.plist",
        "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
        "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
        "PRODUCT_BUNDLE_IDENTIFIER": "com.standpulse.app",
        "PRODUCT_NAME": "$(TARGET_NAME)",
        "SDKROOT": "iphoneos",
        "TARGETED_DEVICE_FAMILY": "1",
    }

    watch_settings = {
        "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
        "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
        "CODE_SIGN_ENTITLEMENTS": "StandPulseWatch/StandPulseWatch.entitlements",
        "INFOPLIST_FILE": "StandPulseWatch/Info.plist",
        "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
        "PRODUCT_BUNDLE_IDENTIFIER": "com.standpulse.app.watchkitapp",
        "PRODUCT_NAME": "$(TARGET_NAME)",
        "SDKROOT": "watchos",
        "SKIP_INSTALL": "YES",
        "TARGETED_DEVICE_FAMILY": "4",
        "WATCHOS_DEPLOYMENT_TARGET": "10.0",
    }

    widget_settings = {
        "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
        "CODE_SIGN_ENTITLEMENTS": "StandPulseWatchWidgets/StandPulseWatchWidgets.entitlements",
        "INFOPLIST_FILE": "StandPulseWatchWidgets/Info.plist",
        "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks", "@executable_path/../../Frameworks"],
        "PRODUCT_BUNDLE_IDENTIFIER": "com.standpulse.app.watchkitapp.widgets",
        "PRODUCT_NAME": "$(TARGET_NAME)",
        "SDKROOT": "watchos",
        "SKIP_INSTALL": "YES",
        "TARGETED_DEVICE_FAMILY": "4",
        "WATCHOS_DEPLOYMENT_TARGET": "10.0",
    }

    tests_settings = {
        "BUNDLE_LOADER": "$(TEST_HOST)",
        "GENERATE_INFOPLIST_FILE": "YES",
        "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
        "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks", "@loader_path/Frameworks"],
        "PRODUCT_BUNDLE_IDENTIFIER": "com.standpulse.app.tests",
        "PRODUCT_NAME": "$(TARGET_NAME)",
        "SDKROOT": "iphoneos",
        "TARGETED_DEVICE_FAMILY": "1",
        "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/StandPulse.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/StandPulse",
    }

    lines.append("\n/* Begin XCBuildConfiguration section */")
    lines.extend(emit_cfg(cfg_proj_dbg, "Debug", proj_debug))
    lines.extend(emit_cfg(cfg_proj_rel, "Release", proj_release))
    lines.extend(emit_cfg(cfg_ios_dbg, "Debug", ios_settings))
    lines.extend(emit_cfg(cfg_ios_rel, "Release", ios_settings))
    lines.extend(emit_cfg(cfg_watch_dbg, "Debug", watch_settings))
    lines.extend(emit_cfg(cfg_watch_rel, "Release", watch_settings))
    lines.extend(emit_cfg(cfg_widget_dbg, "Debug", widget_settings))
    lines.extend(emit_cfg(cfg_widget_rel, "Release", widget_settings))
    lines.extend(emit_cfg(cfg_tests_dbg, "Debug", tests_settings))
    lines.extend(emit_cfg(cfg_tests_rel, "Release", tests_settings))
    lines.append("/* End XCBuildConfiguration section */")

    lines.append("\n/* Begin XCConfigurationList section */")
    for clist, label, dbg, rel in [
        (cfg_proj_list, 'Build configuration list for PBXProject "StandPulse"', cfg_proj_dbg, cfg_proj_rel),
        (cfg_ios_list, 'Build configuration list for PBXNativeTarget "StandPulse"', cfg_ios_dbg, cfg_ios_rel),
        (cfg_watch_list, 'Build configuration list for PBXNativeTarget "StandPulseWatchApp"', cfg_watch_dbg, cfg_watch_rel),
        (cfg_widget_list, 'Build configuration list for PBXNativeTarget "StandPulseWatchWidgets"', cfg_widget_dbg, cfg_widget_rel),
        (cfg_tests_list, 'Build configuration list for PBXNativeTarget "StandPulseTests"', cfg_tests_dbg, cfg_tests_rel),
    ]:
        lines.extend([
            f"\t\t{clist} /* {label} */ = {{",
            "\t\t\tisa = XCConfigurationList;",
            "\t\t\tbuildConfigurations = (",
            f"\t\t\t\t{dbg} /* Debug */,",
            f"\t\t\t\t{rel} /* Release */,",
            "\t\t\t);",
            "\t\t\tdefaultConfigurationIsVisible = 0;",
            "\t\t\tdefaultConfigurationName = Release;",
            "\t\t};",
        ])
    lines.append("/* End XCConfigurationList section */")

    lines.extend(["\t};", f"\trootObject = {proj_id} /* Project object */;", "}"])
    return "\n".join(lines) + "\n"


def generate_scheme(target_id: str, buildable_name: str, blueprint_name: str, test_entries=None) -> str:
    test_xml = ""
    if test_entries:
        items = "\n".join(
            f"""         <TestableReference
            skipped = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{tid}"
               BuildableName = "{bname}"
               BlueprintName = "{bpname}"
               ReferencedContainer = "container:StandPulse.xcodeproj">
            </BuildableReference>
         </TestableReference>"""
            for tid, bname, bpname in test_entries
        )
        test_xml = f"""      <Testables>
{items}
      </Testables>"""
    else:
        test_xml = """      <Testables>
      </Testables>"""

    return f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{target_id}"
               BuildableName = "{buildable_name}"
               BlueprintName = "{blueprint_name}"
               ReferencedContainer = "container:StandPulse.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
{test_xml}
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target_id}"
            BuildableName = "{buildable_name}"
            BlueprintName = "{blueprint_name}"
            ReferencedContainer = "container:StandPulse.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target_id}"
            BuildableName = "{buildable_name}"
            BlueprintName = "{blueprint_name}"
            ReferencedContainer = "container:StandPulse.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""


def main():
    root = Path(__file__).resolve().parent.parent
    xcodeproj = root / "StandPulse.xcodeproj"
    schemes_dir = xcodeproj / "xcshareddata" / "xcschemes"
    schemes_dir.mkdir(parents=True, exist_ok=True)

    pbxproj_text = generate_pbxproj(root)
    (xcodeproj / "project.pbxproj").write_text(pbxproj_text, encoding="utf-8")

    t_ios_id = make_id("target:StandPulse")
    t_watch_id = make_id("target:StandPulseWatchApp")
    t_widget_id = make_id("target:StandPulseWatchWidgets")
    t_tests_id = make_id("target:StandPulseTests")

    (schemes_dir / "StandPulse.xcscheme").write_text(
        generate_scheme(
            t_ios_id,
            "StandPulse.app",
            "StandPulse",
            test_entries=[(t_tests_id, "StandPulseTests.xctest", "StandPulseTests")],
        ),
        encoding="utf-8",
    )
    (schemes_dir / "StandPulseWatchApp.xcscheme").write_text(
        generate_scheme(t_watch_id, "StandPulseWatchApp.app", "StandPulseWatchApp"),
        encoding="utf-8",
    )
    (schemes_dir / "StandPulseWatchWidgets.xcscheme").write_text(
        generate_scheme(t_widget_id, "StandPulseWatchWidgets.appex", "StandPulseWatchWidgets"),
        encoding="utf-8",
    )

    print("Generated StandPulse.xcodeproj and 3 shared Xcode schemes.")


if __name__ == "__main__":
    main()
