#!/usr/bin/env python3
"""Regenerate BarkMac.xcodeproj. The checked-in project is the output of this script."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJ = ROOT / "BarkMac.xcodeproj"


def ident(number: int) -> str:
    return f"AC{number:022X}"


class Ids:
    def __init__(self) -> None:
        self._n = 1

    def next(self) -> str:
        value = ident(self._n)
        self._n += 1
        return value


def main() -> None:
    ids = Ids()
    project_id = ids.next()
    target_id = ids.next()
    product_ref = ids.next()
    sources_phase = ids.next()
    frameworks_phase = ids.next()
    resources_phase = ids.next()
    target_config_list = ids.next()
    project_config_list = ids.next()
    debug_target = ids.next()
    release_target = ids.next()
    debug_project = ids.next()
    release_project = ids.next()
    main_group = ids.next()
    app_group = ids.next()
    core_group = ids.next()
    sources_group = ids.next()
    signing_group = ids.next()
    products_group = ids.next()

    compiled = {
        "App": [
            "APNsTokenClient.swift",
            "AppDelegate.swift",
            "AppModel.swift",
            "LiveBarkRegisterTransport.swift",
            "LoginItemPolicy.swift",
            "MacNotificationSDKProbe.swift",
            "main.swift",
            "MainWindowView.swift",
            "ReceivedHistoryModel.swift",
            "SettingsExtras.swift",
            "SoundPlayback.swift",
            "StatusMenuController.swift",
            "WindowPresenter.swift",
        ],
        "Core": [
            "APNsTokenPolicy.swift",
            "AddressDraft.swift",
            "AppStorageKeys.swift",
            "ArchivePolicy.swift",
            "CryptoSettings.swift",
            "DeliveryStages.swift",
            "DockPolicy.swift",
            "EverydayCopy.swift",
            "HistoryLocation.swift",
            "KeyIsolation.swift",
            "NoticeLink.swift",
            "NotificationPermissionCopy.swift",
            "PrivacySummary.swift",
            "PushLink.swift",
            "RegistrationGate.swift",
            "RegistrationPolicy.swift",
            "ReceivedHistory.swift",
            "SavedServers.swift",
            "ServerKeyBook.swift",
            "SoundLibrary.swift",
            "WindowPolicy.swift",
        ],
        "Widget": [
            "BarkMacWidget.swift",
        ],
        "Shared": [
            "PushDecryptor.swift",
        ],
        "NotificationService": [
            "NotificationService.swift",
        ],
    }
    uncompiled = {
        "App": ["Info.plist", "Assets.xcassets"],
        "Core": ["BarkHTTPShape.swift"],
        "Signing": [
            "AppGroup.entitlements.example",
            "Local.xcconfig.example",
            "Push.entitlements.example",
            "Unsigned.xcconfig",
        ],
        "Root": ["Package.swift", "README.md"],
        "Widget": ["Info.plist"],
        "NotificationService": ["Info.plist"],
    }

    file_refs = {}
    build_files = []
    listed = {
        "App": compiled["App"] + uncompiled["App"],
        "Core": compiled["Core"] + uncompiled["Core"],
        "Signing": uncompiled["Signing"],
        "Root": uncompiled["Root"],
        "Widget": compiled["Widget"] + uncompiled["Widget"],
        "Shared": compiled["Shared"],
        "NotificationService": compiled["NotificationService"] + uncompiled["NotificationService"],
    }
    for folder, names in listed.items():
        for name in names:
            file_refs[(folder, name)] = ids.next()

    for folder in ("App", "Core", "Shared"):
        for name in compiled[folder]:
            build_files.append((ids.next(), file_refs[(folder, name)], name, "Sources"))
    widget_sources = [("Widget", "BarkMacWidget.swift"), ("Core", "ReceivedHistory.swift"), ("Core", "HistoryLocation.swift"), ("Core", "NoticeLink.swift")]
    widget_build_files = []
    for folder, name in widget_sources:
        widget_build_files.append((ids.next(), file_refs[(folder, name)], name, "Sources"))
    widget_target = ids.next()
    widget_product = ids.next()
    widget_sources_phase = ids.next()
    widget_frameworks_phase = ids.next()
    embed_phase = ids.next()
    widget_config_list = ids.next()
    widget_debug = ids.next()
    widget_release = ids.next()
    widget_group = ids.next()
    dependency = ids.next()
    proxy = ids.next()
    embed_build = ids.next()
    nse_sources = [
        ("NotificationService", "NotificationService.swift"),
        ("Shared", "PushDecryptor.swift"),
        ("Core", "ReceivedHistory.swift"),
        ("Core", "HistoryLocation.swift"),
        ("Core", "NoticeLink.swift"),
        ("Core", "ArchivePolicy.swift"),
        ("Core", "CryptoSettings.swift"),
        ("Core", "SoundLibrary.swift"),
    ]
    nse_build_files = []
    for folder, name in nse_sources:
        nse_build_files.append((ids.next(), file_refs[(folder, name)], name, "Sources"))
    nse_target = ids.next()
    nse_product = ids.next()
    nse_sources_phase = ids.next()
    nse_frameworks_phase = ids.next()
    nse_config_list = ids.next()
    nse_debug = ids.next()
    nse_release = ids.next()
    nse_group = ids.next()
    shared_group = ids.next()
    nse_dependency = ids.next()
    nse_proxy = ids.next()
    nse_embed_build = ids.next()
    resource_files = []
    for name in ("Assets.xcassets",):
        resource_files.append((ids.next(), file_refs[("App", name)], name, "Resources"))
    sound_names = sorted(p.name for p in (ROOT.parent / "Sounds").glob("*.caf"))
    sounds_group = ids.next()
    for name in sound_names:
        file_refs[("Sounds", name)] = ids.next()
    for name in sound_names:
        resource_files.append((ids.next(), file_refs[("Sounds", name)], name, "Resources"))

    def file_ref(folder: str, name: str, kind: str) -> str:
        return (
            f"\t\t{file_refs[(folder, name)]} /* {name} */ = {{\n"
            f"\t\t\tisa = PBXFileReference;\n"
            f"\t\t\tlastKnownFileType = {kind};\n"
            f"\t\t\tpath = {name};\n"
            f"\t\t\tsourceTree = \"<group>\";\n"
            f"\t\t}};\n"
        )

    kinds = {
        ".swift": "sourcecode.swift",
        ".plist": "text.plist.xml",
        ".example": "text",
        ".md": "net.daringfireball.markdown",
    }

    def kind_for(name: str) -> str:
        if name == "Assets.xcassets":
            return "folder.assetcatalog"
        if name.endswith(".xcconfig"):
            return "text.xcconfig"
        if name.endswith(".xcconfig.example") or name.endswith(".entitlements.example"):
            return "text"
        return kinds[Path(name).suffix]

    file_ref_text = []
    file_ref_text.append(
        f"\t\t{product_ref} /* BarkMac.app */ = {{\n"
        "\t\t\tisa = PBXFileReference;\n"
        "\t\t\texplicitFileType = wrapper.application;\n"
        "\t\t\tincludeInIndex = 0;\n"
        "\t\t\tpath = BarkMac.app;\n"
        "\t\t\tsourceTree = BUILT_PRODUCTS_DIR;\n"
        "\t\t};\n"
    )
    file_ref_text.append(
        f"\t\t{widget_product} /* BarkMacWidget.appex */ = {{\n"
        "\t\t\tisa = PBXFileReference;\n"
        "\t\t\texplicitFileType = \"wrapper.app-extension\";\n"
        "\t\t\tincludeInIndex = 0;\n"
        "\t\t\tpath = BarkMacWidget.appex;\n"
        "\t\t\tsourceTree = BUILT_PRODUCTS_DIR;\n"
        "\t\t};\n"
    )
    file_ref_text.append(
        f"\t\t{nse_product} /* BarkMacNotificationService.appex */ = {{\n"
        "\t\t\tisa = PBXFileReference;\n"
        "\t\t\texplicitFileType = \"wrapper.app-extension\";\n"
        "\t\t\tincludeInIndex = 0;\n"
        "\t\t\tpath = BarkMacNotificationService.appex;\n"
        "\t\t\tsourceTree = BUILT_PRODUCTS_DIR;\n"
        "\t\t};\n"
    )
    for folder, names in compiled.items():
        for name in names:
            file_ref_text.append(file_ref(folder, name, kind_for(name)))
    for folder, names in uncompiled.items():
        for name in names:
            file_ref_text.append(file_ref(folder, name, kind_for(name)))
    for name in sound_names:
        file_ref_text.append(file_ref("Sounds", name, "file"))

    build_text = []
    for build_id, ref, name, phase in build_files + widget_build_files + nse_build_files + resource_files:
        build_text.append(
            f"\t\t{build_id} /* {name} in {phase} */ = {{\n"
            "\t\t\tisa = PBXBuildFile;\n"
            f"\t\t\tfileRef = {ref} /* {name} */;\n"
            "\t\t};\n"
        )
    build_text.append(
        f"\t\t{embed_build} /* BarkMacWidget.appex in Embed Foundation Extensions */ = {{\n"
        "\t\t\tisa = PBXBuildFile;\n"
        f"\t\t\tfileRef = {widget_product} /* BarkMacWidget.appex */;\n"
        "\t\t\tsettings = {ATTRIBUTES = (RemoveHeadersOnCopy, );};\n"
        "\t\t};\n"
    )
    build_text.append(
        f"\t\t{nse_embed_build} /* BarkMacNotificationService.appex in Embed Foundation Extensions */ = {{\n"
        "\t\t\tisa = PBXBuildFile;\n"
        f"\t\t\tfileRef = {nse_product} /* BarkMacNotificationService.appex */;\n"
        "\t\t\tsettings = {ATTRIBUTES = (RemoveHeadersOnCopy, );};\n"
        "\t\t};\n"
    )

    def children(folder: str, names: list[str]) -> str:
        return "".join(f"\t\t\t\t{file_refs[(folder, name)]} /* {name} */,\n" for name in names)

    app_names = compiled["App"] + uncompiled["App"]
    core_names = compiled["Core"] + uncompiled["Core"]

    source_lines = "".join(
        f"\t\t\t\t{build_id} /* {name} in Sources */,\n" for build_id, _, name, _ in build_files
    )
    widget_source_lines = "".join(
        f"\t\t\t\t{build_id} /* {name} in Sources */,\n" for build_id, _, name, _ in widget_build_files
    )
    nse_source_lines = "".join(
        f"\t\t\t\t{build_id} /* {name} in Sources */,\n" for build_id, _, name, _ in nse_build_files
    )
    nse_settings = """
				APPLICATION_EXTENSION_API_ONLY = YES;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = NotificationService/Info.plist;
				INFOPLIST_PREPROCESS = YES;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/../Frameworks",
					"@executable_path/../../../../Frameworks",
				);
				MARKETING_VERSION = 0.1.0;
				PRODUCT_BUNDLE_IDENTIFIER = "$(BARK_MAC_NSE_BUNDLE_ID)";
				PRODUCT_NAME = BarkMacNotificationService;
				SKIP_INSTALL = YES;
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.0;
"""
    resource_lines = "".join(
        f"\t\t\t\t{build_id} /* {name} in Resources */,\n" for build_id, _, name, _ in resource_files
    )

    target_settings = """
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				COMBINE_HIDPI_IMAGES = YES;
				CURRENT_PROJECT_VERSION = 1;
				ENABLE_HARDENED_RUNTIME = NO;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = App/Info.plist;
				INFOPLIST_PREPROCESS = YES;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/../Frameworks",
				);
				MARKETING_VERSION = 0.1.0;
				PRODUCT_NAME = BarkMac;
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.0;
"""
    widget_settings = """
				APPLICATION_EXTENSION_API_ONLY = YES;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = Widget/Info.plist;
				INFOPLIST_PREPROCESS = YES;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/../Frameworks",
					"@executable_path/../../../../Frameworks",
				);
				MARKETING_VERSION = 0.1.0;
				PRODUCT_BUNDLE_IDENTIFIER = "$(BARK_MAC_WIDGET_BUNDLE_ID)";
				PRODUCT_NAME = BarkMacWidget;
				SKIP_INSTALL = YES;
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.0;
"""

    pbx = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{

/* Begin PBXBuildFile section */
{''.join(build_text)}/* End PBXBuildFile section */

/* Begin PBXFileReference section */
{''.join(file_ref_text)}/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		{frameworks_phase} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		{main_group} = {{
			isa = PBXGroup;
			children = (
				{app_group} /* App */,
				{widget_group} /* Widget */,
				{nse_group} /* NotificationService */,
				{shared_group} /* Shared */,
				{sources_group} /* Sources */,
				{signing_group} /* Signing */,
				{sounds_group} /* Sounds */,
				{file_refs[("Root", "Package.swift")]} /* Package.swift */,
				{file_refs[("Root", "README.md")]} /* README.md */,
				{products_group} /* Products */,
			);
			sourceTree = "<group>";
		}};
		{app_group} /* App */ = {{
			isa = PBXGroup;
			children = (
{children("App", app_names)}			);
			path = App;
			sourceTree = "<group>";
		}};
		{widget_group} /* Widget */ = {{
			isa = PBXGroup;
			children = (
{children("Widget", compiled["Widget"] + uncompiled["Widget"])}			);
			path = Widget;
			sourceTree = "<group>";
		}};
		{nse_group} /* NotificationService */ = {{
			isa = PBXGroup;
			children = (
{children("NotificationService", compiled["NotificationService"] + uncompiled["NotificationService"])}			);
			path = NotificationService;
			sourceTree = "<group>";
		}};
		{shared_group} /* Shared */ = {{
			isa = PBXGroup;
			children = (
{children("Shared", compiled["Shared"])}			);
			path = Shared;
			sourceTree = "<group>";
		}};
		{sources_group} /* Sources */ = {{
			isa = PBXGroup;
			children = (
				{core_group} /* BarkMacCore */,
			);
			path = Sources;
			sourceTree = "<group>";
		}};
		{core_group} /* BarkMacCore */ = {{
			isa = PBXGroup;
			children = (
{children("Core", core_names)}			);
			path = BarkMacCore;
			sourceTree = "<group>";
		}};
		{sounds_group} /* Sounds */ = {{
			isa = PBXGroup;
			children = (
{"".join(f"\t\t\t\t{file_refs[('Sounds', name)]} /* {name} */,\n" for name in sound_names)}			);
			name = Sounds;
			path = "../Sounds";
			sourceTree = "<group>";
		}};
		{signing_group} /* Signing */ = {{
			isa = PBXGroup;
			children = (
{children("Signing", uncompiled["Signing"])}			);
			path = Signing;
			sourceTree = "<group>";
		}};
		{products_group} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{product_ref} /* BarkMac.app */,
				{widget_product} /* BarkMacWidget.appex */,
				{nse_product} /* BarkMacNotificationService.appex */,
			);
			name = Products;
			sourceTree = "<group>";
		}};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{target_id} /* BarkMac */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {target_config_list} /* Build configuration list for PBXNativeTarget "BarkMac" */;
			buildPhases = (
				{sources_phase} /* Sources */,
				{frameworks_phase} /* Frameworks */,
				{resources_phase} /* Resources */,
				{embed_phase} /* Embed Foundation Extensions */,
			);
			buildRules = (
			);
			dependencies = (
				{dependency} /* PBXTargetDependency */,
				{nse_dependency} /* PBXTargetDependency */,
			);
			name = BarkMac;
			productName = BarkMac;
			productReference = {product_ref} /* BarkMac.app */;
			productType = "com.apple.product-type.application";
		}};
		{widget_target} /* BarkMacWidget */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {widget_config_list} /* Build configuration list for PBXNativeTarget "BarkMacWidget" */;
			buildPhases = (
				{widget_sources_phase} /* Sources */,
				{widget_frameworks_phase} /* Frameworks */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = BarkMacWidget;
			productName = BarkMacWidget;
			productReference = {widget_product} /* BarkMacWidget.appex */;
			productType = "com.apple.product-type.app-extension";
		}};
		{nse_target} /* BarkMacNotificationService */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {nse_config_list} /* Build configuration list for PBXNativeTarget "BarkMacNotificationService" */;
			buildPhases = (
				{nse_sources_phase} /* Sources */,
				{nse_frameworks_phase} /* Frameworks */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = BarkMacNotificationService;
			productName = BarkMacNotificationService;
			productReference = {nse_product} /* BarkMacNotificationService.appex */;
			productType = "com.apple.product-type.app-extension";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{project_id} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastUpgradeCheck = 1500;
				TargetAttributes = {{
					{target_id} = {{
						CreatedOnToolsVersion = 15.0;
					}};
					{widget_target} = {{
						CreatedOnToolsVersion = 15.0;
					}};
					{nse_target} = {{
						CreatedOnToolsVersion = 15.0;
					}};
				}};
			}};
			buildConfigurationList = {project_config_list} /* Build configuration list for PBXProject "BarkMac" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = "zh-Hans";
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
				"zh-Hans",
			);
			mainGroup = {main_group};
			productRefGroup = {products_group} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{target_id} /* BarkMac */,
				{widget_target} /* BarkMacWidget */,
				{nse_target} /* BarkMacNotificationService */,
			);
		}};
/* End PBXProject section */

/* Begin PBXContainerItemProxy section */
		{proxy} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = {project_id} /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = {widget_target};
			remoteInfo = BarkMacWidget;
		}};
		{nse_proxy} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = {project_id} /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = {nse_target};
			remoteInfo = BarkMacNotificationService;
		}};
/* End PBXContainerItemProxy section */

/* Begin PBXCopyFilesBuildPhase section */
		{embed_phase} /* Embed Foundation Extensions */ = {{
			isa = PBXCopyFilesBuildPhase;
			buildActionMask = 2147483647;
			dstPath = "";
			dstSubfolderSpec = 13;
			files = (
				{embed_build} /* BarkMacWidget.appex in Embed Foundation Extensions */,
				{nse_embed_build} /* BarkMacNotificationService.appex in Embed Foundation Extensions */,
			);
			name = "Embed Foundation Extensions";
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXCopyFilesBuildPhase section */

/* Begin PBXResourcesBuildPhase section */
		{resources_phase} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{resource_lines}			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{sources_phase} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{source_lines}			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{widget_sources_phase} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{widget_source_lines}			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{nse_sources_phase} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{nse_source_lines}			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin PBXTargetDependency section */
		{dependency} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = {widget_target} /* BarkMacWidget */;
			targetProxy = {proxy} /* PBXContainerItemProxy */;
		}};
		{nse_dependency} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = {nse_target} /* BarkMacNotificationService */;
			targetProxy = {nse_proxy} /* PBXContainerItemProxy */;
		}};
/* End PBXTargetDependency section */

/* Begin PBXFrameworksBuildPhase section for the widget is above; this phase is the widget's empty list. */
		{widget_frameworks_phase} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{nse_frameworks_phase} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};

/* Begin XCBuildConfiguration section */
		{debug_project} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_NS_ASSERTIONS = YES;
				GCC_DYNAMIC_NO_PIC = NO;
				MACOSX_DEPLOYMENT_TARGET = 12.0;
				ONLY_ACTIVE_ARCH = YES;
				SDKROOT = macosx;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
			}};
			name = Debug;
		}};
		{release_project} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				MACOSX_DEPLOYMENT_TARGET = 12.0;
				SDKROOT = macosx;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_OPTIMIZATION_LEVEL = "-O";
			}};
			name = Release;
		}};
		{debug_target} /* Debug */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {file_refs[("Signing", "Unsigned.xcconfig")]} /* Unsigned.xcconfig */;
			buildSettings = {{
{target_settings}			}};
			name = Debug;
		}};
		{release_target} /* Release */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {file_refs[("Signing", "Unsigned.xcconfig")]} /* Unsigned.xcconfig */;
			buildSettings = {{
{target_settings}			}};
			name = Release;
		}};
		{widget_debug} /* Debug */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {file_refs[("Signing", "Unsigned.xcconfig")]} /* Unsigned.xcconfig */;
			buildSettings = {{
{widget_settings}			}};
			name = Debug;
		}};
		{widget_release} /* Release */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {file_refs[("Signing", "Unsigned.xcconfig")]} /* Unsigned.xcconfig */;
			buildSettings = {{
{widget_settings}			}};
			name = Release;
		}};
		{nse_debug} /* Debug */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {file_refs[("Signing", "Unsigned.xcconfig")]} /* Unsigned.xcconfig */;
			buildSettings = {{
{nse_settings}			}};
			name = Debug;
		}};
		{nse_release} /* Release */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {file_refs[("Signing", "Unsigned.xcconfig")]} /* Unsigned.xcconfig */;
			buildSettings = {{
{nse_settings}			}};
			name = Release;
		}};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{project_config_list} /* Build configuration list for PBXProject "BarkMac" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{debug_project} /* Debug */,
				{release_project} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{target_config_list} /* Build configuration list for PBXNativeTarget "BarkMac" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{debug_target} /* Debug */,
				{release_target} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{widget_config_list} /* Build configuration list for PBXNativeTarget "BarkMacWidget" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{widget_debug} /* Debug */,
				{widget_release} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{nse_config_list} /* Build configuration list for PBXNativeTarget "BarkMacNotificationService" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{nse_debug} /* Debug */,
				{nse_release} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */
	}};
	rootObject = {project_id} /* Project object */;
}}
"""

    project_dir = PROJ
    project_dir.mkdir(parents=True, exist_ok=True)
    (project_dir / "project.pbxproj").write_text(pbx, encoding="utf-8")

    scheme_dir = project_dir / "xcshareddata" / "xcschemes"
    scheme_dir.mkdir(parents=True, exist_ok=True)
    scheme = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1500"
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
               BuildableName = "BarkMac.app"
               BlueprintName = "BarkMac"
               ReferencedContainer = "container:BarkMac.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{widget_target}"
               BuildableName = "BarkMacWidget.appex"
               BlueprintName = "BarkMacWidget"
               ReferencedContainer = "container:BarkMac.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{nse_target}"
               BuildableName = "BarkMacNotificationService.appex"
               BlueprintName = "BarkMacNotificationService"
               ReferencedContainer = "container:BarkMac.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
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
            BuildableName = "BarkMac.app"
            BlueprintName = "BarkMac"
            ReferencedContainer = "container:BarkMac.xcodeproj">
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
            BuildableName = "BarkMac.app"
            BlueprintName = "BarkMac"
            ReferencedContainer = "container:BarkMac.xcodeproj">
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
    (scheme_dir / "BarkMac.xcscheme").write_text(scheme, encoding="utf-8")
    print(f"wrote {project_dir / 'project.pbxproj'}")
    print(f"target {target_id}")


if __name__ == "__main__":
    main()
