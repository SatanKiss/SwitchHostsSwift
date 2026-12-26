#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""根据源码目录生成 SwitchHostsSwift.xcodeproj/project.pbxproj（兼容 Xcode 11+）。
新增/删除 Swift 文件后重新运行本脚本即可。"""
import hashlib
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR_NAME = "SwitchHostsSwift"
SRC = os.path.join(ROOT, SRC_DIR_NAME)


def uid(name: str) -> str:
    return hashlib.md5(("switchhosts:" + name).encode("utf-8")).hexdigest()[:24].upper()


swift_files = []
for dirpath, dirnames, filenames in os.walk(SRC):
    dirnames.sort()
    for fn in sorted(filenames):
        if fn.endswith(".swift"):
            rel = os.path.relpath(os.path.join(dirpath, fn), SRC)
            swift_files.append(rel)
swift_files.sort()

# 分组：一级子目录
groups = {}
for rel in swift_files:
    parts = rel.split(os.sep)
    g = parts[0] if len(parts) > 1 else ""
    groups.setdefault(g, []).append(rel)

lines = []
w = lines.append
w("// !$*UTF8*$!")
w("{")
w("\tarchiveVersion = 1;")
w("\tclasses = {")
w("\t};")
w("\tobjectVersion = 50;")
w("\tobjects = {")
w("")

# PBXBuildFile & PBXFileReference
w("/* Begin PBXBuildFile section */")
for rel in swift_files:
    w("\t\t%s /* %s in Sources */ = {isa = PBXBuildFile; fileRef = %s /* %s */; };"
      % (uid("build:" + rel), os.path.basename(rel), uid("file:" + rel), os.path.basename(rel)))
w("/* End PBXBuildFile section */")
w("")
w("/* Begin PBXFileReference section */")
for rel in swift_files:
    w("\t\t%s /* %s */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = %s; sourceTree = \"<group>\"; };"
      % (uid("file:" + rel), os.path.basename(rel), os.path.basename(rel)))
w("\t\t%s /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = \"<group>\"; };"
  % uid("file:Info.plist"))
w("\t\t%s /* SwitchHostsSwift.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = SwitchHostsSwift.app; sourceTree = BUILT_PRODUCTS_DIR; };"
  % uid("product"))
w("/* End PBXFileReference section */")
w("")

# PBXFrameworksBuildPhase
w("/* Begin PBXFrameworksBuildPhase section */")
w("\t\t%s /* Frameworks */ = {" % uid("phase:frameworks"))
w("\t\t\tisa = PBXFrameworksBuildPhase;")
w("\t\t\tbuildActionMask = 2147483647;")
w("\t\t\tfiles = (")
w("\t\t\t);")
w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
w("\t\t};")
w("/* End PBXFrameworksBuildPhase section */")
w("")

# PBXGroup
w("/* Begin PBXGroup section */")
w("\t\t%s = {" % uid("group:main"))
w("\t\t\tisa = PBXGroup;")
w("\t\t\tchildren = (")
w("\t\t\t\t%s /* SwitchHostsSwift */," % uid("group:src"))
w("\t\t\t\t%s /* Products */," % uid("group:products"))
w("\t\t\t);")
w("\t\t\tsourceTree = \"<group>\";")
w("\t\t};")
w("\t\t%s /* Products */ = {" % uid("group:products"))
w("\t\t\tisa = PBXGroup;")
w("\t\t\tchildren = (")
w("\t\t\t\t%s /* SwitchHostsSwift.app */," % uid("product"))
w("\t\t\t);")
w("\t\t\tname = Products;")
w("\t\t\tsourceTree = \"<group>\";")
w("\t\t};")
w("\t\t%s /* SwitchHostsSwift */ = {" % uid("group:src"))
w("\t\t\tisa = PBXGroup;")
w("\t\t\tchildren = (")
for g in sorted(groups.keys()):
    if g:
        w("\t\t\t\t%s /* %s */," % (uid("group:" + g), g))
for rel in groups.get("", []):
    w("\t\t\t\t%s /* %s */," % (uid("file:" + rel), os.path.basename(rel)))
w("\t\t\t\t%s /* Info.plist */," % uid("file:Info.plist"))
w("\t\t\t);")
w("\t\t\tpath = SwitchHostsSwift;")
w("\t\t\tsourceTree = \"<group>\";")
w("\t\t};")
for g in sorted(groups.keys()):
    if not g:
        continue
    w("\t\t%s /* %s */ = {" % (uid("group:" + g), g))
    w("\t\t\tisa = PBXGroup;")
    w("\t\t\tchildren = (")
    for rel in groups[g]:
        w("\t\t\t\t%s /* %s */," % (uid("file:" + rel), os.path.basename(rel)))
    w("\t\t\t);")
    w("\t\t\tpath = %s;" % g)
    w("\t\t\tsourceTree = \"<group>\";")
    w("\t\t};")
w("/* End PBXGroup section */")
w("")

# PBXNativeTarget
w("/* Begin PBXNativeTarget section */")
w("\t\t%s /* SwitchHostsSwift */ = {" % uid("target"))
w("\t\t\tisa = PBXNativeTarget;")
w("\t\t\tbuildConfigurationList = %s /* Build configuration list for PBXNativeTarget */;" % uid("conflist:target"))
w("\t\t\tbuildPhases = (")
w("\t\t\t\t%s /* Sources */," % uid("phase:sources"))
w("\t\t\t\t%s /* Frameworks */," % uid("phase:frameworks"))
w("\t\t\t\t%s /* Resources */," % uid("phase:resources"))
w("\t\t\t);")
w("\t\t\tbuildRules = (")
w("\t\t\t);")
w("\t\t\tdependencies = (")
w("\t\t\t);")
w("\t\t\tname = SwitchHostsSwift;")
w("\t\t\tproductName = SwitchHostsSwift;")
w("\t\t\tproductReference = %s /* SwitchHostsSwift.app */;" % uid("product"))
w("\t\t\tproductType = \"com.apple.product-type.application\";")
w("\t\t};")
w("/* End PBXNativeTarget section */")
w("")

# PBXProject
w("/* Begin PBXProject section */")
w("\t\t%s /* Project object */ = {" % uid("project"))
w("\t\t\tisa = PBXProject;")
w("\t\t\tattributes = {")
w("\t\t\t\tLastUpgradeCheck = 1100;")
w("\t\t\t\tTargetAttributes = {")
w("\t\t\t\t\t%s = {" % uid("target"))
w("\t\t\t\t\t\tCreatedOnToolsVersion = 11.0;")
w("\t\t\t\t\t};")
w("\t\t\t\t};")
w("\t\t\t};")
w("\t\t\tbuildConfigurationList = %s /* Build configuration list for PBXProject */;" % uid("conflist:project"))
w("\t\t\tcompatibilityVersion = \"Xcode 9.3\";")
w("\t\t\tdevelopmentRegion = zh_CN;")
w("\t\t\thasScannedForEncodings = 0;")
w("\t\t\tknownRegions = (")
w("\t\t\t\tzh_CN,")
w("\t\t\t\ten,")
w("\t\t\t\tBase,")
w("\t\t\t);")
w("\t\t\tmainGroup = %s;" % uid("group:main"))
w("\t\t\tproductRefGroup = %s /* Products */;" % uid("group:products"))
w("\t\t\tprojectDirPath = \"\";")
w("\t\t\tprojectRoot = \"\";")
w("\t\t\ttargets = (")
w("\t\t\t\t%s /* SwitchHostsSwift */," % uid("target"))
w("\t\t\t);")
w("\t\t};")
w("/* End PBXProject section */")
w("")

# PBXResourcesBuildPhase
w("/* Begin PBXResourcesBuildPhase section */")
w("\t\t%s /* Resources */ = {" % uid("phase:resources"))
w("\t\t\tisa = PBXResourcesBuildPhase;")
w("\t\t\tbuildActionMask = 2147483647;")
w("\t\t\tfiles = (")
w("\t\t\t);")
w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
w("\t\t};")
w("/* End PBXResourcesBuildPhase section */")
w("")

# PBXSourcesBuildPhase
w("/* Begin PBXSourcesBuildPhase section */")
w("\t\t%s /* Sources */ = {" % uid("phase:sources"))
w("\t\t\tisa = PBXSourcesBuildPhase;")
w("\t\t\tbuildActionMask = 2147483647;")
w("\t\t\tfiles = (")
for rel in swift_files:
    w("\t\t\t\t%s /* %s in Sources */," % (uid("build:" + rel), os.path.basename(rel)))
w("\t\t\t);")
w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
w("\t\t};")
w("/* End PBXSourcesBuildPhase section */")
w("")

# XCBuildConfiguration
common_debug = [
    ("ALWAYS_SEARCH_USER_PATHS", "NO"),
    ("CLANG_ENABLE_MODULES", "YES"),
    ("CLANG_ENABLE_OBJC_ARC", "YES"),
    ("COPY_PHASE_STRIP", "NO"),
    ("DEBUG_INFORMATION_FORMAT", "dwarf"),
    ("ENABLE_STRICT_OBJC_MSGSEND", "YES"),
    ("ENABLE_TESTABILITY", "YES"),
    ("GCC_DYNAMIC_NO_PIC", "NO"),
    ("GCC_OPTIMIZATION_LEVEL", "0"),
    ("GCC_PREPROCESSOR_DEFINITIONS", '("DEBUG=1", "$(inherited)")'),
    ("MACOSX_DEPLOYMENT_TARGET", "10.15"),
    ("ONLY_ACTIVE_ARCH", "YES"),
    ("SDKROOT", "macosx"),
    ("SWIFT_ACTIVE_COMPILATION_CONDITIONS", "DEBUG"),
    ("SWIFT_OPTIMIZATION_LEVEL", "-Onone"),
    ("SWIFT_VERSION", "5.0"),
]
common_release = [
    ("ALWAYS_SEARCH_USER_PATHS", "NO"),
    ("CLANG_ENABLE_MODULES", "YES"),
    ("CLANG_ENABLE_OBJC_ARC", "YES"),
    ("COPY_PHASE_STRIP", "NO"),
    ("DEBUG_INFORMATION_FORMAT", '"dwarf-with-dsym"'),
    ("ENABLE_NS_ASSERTIONS", "NO"),
    ("ENABLE_STRICT_OBJC_MSGSEND", "YES"),
    ("MACOSX_DEPLOYMENT_TARGET", "10.15"),
    ("SDKROOT", "macosx"),
    ("SWIFT_COMPILATION_MODE", "wholemodule"),
    ("SWIFT_OPTIMIZATION_LEVEL", "-O"),
    ("SWIFT_VERSION", "5.0"),
    ("VALIDATE_PRODUCT", "YES"),
]
target_common = [
    ("CODE_SIGN_IDENTITY", '"-"'),
    ("CODE_SIGN_STYLE", "Manual"),
    ("COMBINE_HIDPI_IMAGES", "YES"),
    ("DEVELOPMENT_TEAM", '""'),
    ("ENABLE_HARDENED_RUNTIME", "NO"),
    ("INFOPLIST_FILE", "SwitchHostsSwift/Info.plist"),
    ("LD_RUNPATH_SEARCH_PATHS", '("$(inherited)", "@executable_path/../Frameworks")'),
    ("PRODUCT_BUNDLE_IDENTIFIER", "net.switchhosts.swift"),
    ("PRODUCT_NAME", '"$(TARGET_NAME)"'),
    ("PROVISIONING_PROFILE_SPECIFIER", '""'),
]


def build_config(key, name, settings):
    w("\t\t%s /* %s */ = {" % (uid("config:" + key), name))
    w("\t\t\tisa = XCBuildConfiguration;")
    w("\t\t\tbuildSettings = {")
    for k, v in settings:
        w("\t\t\t\t%s = %s;" % (k, v))
    w("\t\t\t};")
    w("\t\t\tname = %s;" % name)
    w("\t\t};")


w("/* Begin XCBuildConfiguration section */")
build_config("project:Debug", "Debug", common_debug)
build_config("project:Release", "Release", common_release)
build_config("target:Debug", "Debug", target_common)
build_config("target:Release", "Release", target_common)
w("/* End XCBuildConfiguration section */")
w("")

# XCConfigurationList
w("/* Begin XCConfigurationList section */")
w("\t\t%s /* Build configuration list for PBXProject */ = {" % uid("conflist:project"))
w("\t\t\tisa = XCConfigurationList;")
w("\t\t\tbuildConfigurations = (")
w("\t\t\t\t%s /* Debug */," % uid("config:project:Debug"))
w("\t\t\t\t%s /* Release */," % uid("config:project:Release"))
w("\t\t\t);")
w("\t\t\tdefaultConfigurationIsVisible = 0;")
w("\t\t\tdefaultConfigurationName = Release;")
w("\t\t};")
w("\t\t%s /* Build configuration list for PBXNativeTarget */ = {" % uid("conflist:target"))
w("\t\t\tisa = XCConfigurationList;")
w("\t\t\tbuildConfigurations = (")
w("\t\t\t\t%s /* Debug */," % uid("config:target:Debug"))
w("\t\t\t\t%s /* Release */," % uid("config:target:Release"))
w("\t\t\t);")
w("\t\t\tdefaultConfigurationIsVisible = 0;")
w("\t\t\tdefaultConfigurationName = Release;")
w("\t\t};")
w("/* End XCConfigurationList section */")
w("")
w("\t};")
w("\trootObject = %s /* Project object */;" % uid("project"))
w("}")

out_dir = os.path.join(ROOT, "SwitchHostsSwift.xcodeproj")
os.makedirs(out_dir, exist_ok=True)
with open(os.path.join(out_dir, "project.pbxproj"), "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")
print("generated %s (%d swift files)" % (os.path.join(out_dir, "project.pbxproj"), len(swift_files)))
