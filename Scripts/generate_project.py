#!/usr/bin/env python3
"""Regenerate the dependency-free CreatorFlow Xcode project."""
from pathlib import Path
from hashlib import sha256
import json

root = Path(__file__).resolve().parents[1]
project = root / "ContentPlanner.xcodeproj"
objects = {}
def obj(key, kind, **fields):
    ident = sha256(key.encode()).hexdigest()[:24].upper()
    assert ident not in objects
    objects[ident] = {"isa": kind, **fields}
    return ident

def serialize(x, depth=0):
    pad = "\t" * depth
    if isinstance(x, dict):
        return "{\n" + "".join(f"{pad}\t{serialize(k)} = {serialize(v,depth+1)};\n" for k,v in x.items()) + pad + "}"
    if isinstance(x, list):
        return "(\n" + "".join(f"{pad}\t{serialize(v,depth+1)},\n" for v in x) + pad + ")"
    if isinstance(x, int):
        return str(x)
    return json.dumps(x, ensure_ascii=True)

def ref(name, path, kind):
    return obj("ref."+name, "PBXFileReference", lastKnownFileType=kind, path=path, sourceTree="<group>")
def product(name, suffix, kind):
    return obj("product."+name, "PBXFileReference", explicitFileType=kind, includeInIndex=0, path=name+suffix, sourceTree="BUILT_PRODUCTS_DIR")
def group(key, children, path=None, name=None):
    fields = dict(children=children, sourceTree="<group>")
    if path is not None: fields["path"] = path
    if name is not None: fields["name"] = name
    return obj("group."+key, "PBXGroup", **fields)
def phase(name, kind, refs):
    buildfiles = [obj(name+".build."+r, "PBXBuildFile", fileRef=r) for r in refs]
    return obj(name, kind, buildActionMask=2147483647, files=buildfiles, runOnlyForDeploymentPostprocessing=0)

common = {
    "IPHONEOS_DEPLOYMENT_TARGET": "17.0", "SDKROOT": "iphoneos",
    "SWIFT_VERSION": "6.0", "SWIFT_STRICT_CONCURRENCY": "complete",
    "TARGETED_DEVICE_FAMILY": "1,2", "CLANG_ENABLE_MODULES": "YES",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES", "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator",
}
def configs(key, settings):
    ids=[]
    for name in ("Debug","Release"):
        s = {**settings}
        if key == "project":
            s.update({"SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG", "SWIFT_OPTIMIZATION_LEVEL": "-Onone", "ENABLE_TESTABILITY": "YES", "DEBUG_INFORMATION_FORMAT": "dwarf", "ONLY_ACTIVE_ARCH": "YES"} if name=="Debug" else {"SWIFT_COMPILATION_MODE": "wholemodule", "SWIFT_OPTIMIZATION_LEVEL": "-O", "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym", "VALIDATE_PRODUCT": "YES"})
        ids.append(obj(key+".config."+name,"XCBuildConfiguration",buildSettings=s,name=name))
    return obj(key+".configs","XCConfigurationList",buildConfigurations=ids,defaultConfigurationIsVisible=0,defaultConfigurationName="Release")

app_sources=[ref(s,s+".swift","sourcecode.swift") for s in ("ContentPlannerApp","Core","ContentView","ScheduleIntent")]
mac_sources=[app_sources[1],app_sources[3]]+[ref(s,s+".swift","sourcecode.swift") for s in ("MacContentPlannerApp","MacContentView")]
assets=ref("assets","Assets.xcassets","folder.assetcatalog")
privacy=ref("privacy","PrivacyInfo.xcprivacy","text.xml")
tests_sources=[ref(s,s+".swift","sourcecode.swift") for s in ("ContentPlannerTests","ContentPlannerUITests")]
app_prod=product("ContentPlanner",".app","wrapper.application")
unit_prod=product("ContentPlannerTests",".xctest","wrapper.cfbundle")
ui_prod=product("ContentPlannerUITests",".xctest","wrapper.cfbundle")
mac_prod=product("ContentPlannerMac",".app","wrapper.application")
mac_test_prod=product("ContentPlannerMacTests",".xctest","wrapper.cfbundle")
products=group("products",[app_prod,unit_prod,ui_prod,mac_prod,mac_test_prod],name="Products")
main=group("main",[group("app",app_sources+mac_sources[2:]+[assets,privacy],path="ContentPlanner"),group("tests",tests_sources,path="Tests"),products])
project_id=sha256(b"project").hexdigest()[:24].upper()

def target(name, kind, out, sources, resources, settings, dependencies):
    phases=[phase(name+".sources","PBXSourcesBuildPhase",sources),phase(name+".frameworks","PBXFrameworksBuildPhase",[]),phase(name+".resources","PBXResourcesBuildPhase",resources)]
    return obj("target."+name,"PBXNativeTarget",buildConfigurationList=configs(name,settings),buildPhases=phases,buildRules=[],dependencies=dependencies,name=name,productName=name,productReference=out,productType=kind)

defaults={"GENERATE_INFOPLIST_FILE":"YES","PRODUCT_NAME":"$(TARGET_NAME)", "CODE_SIGN_STYLE":"Automatic"}
app=target("ContentPlanner","com.apple.product-type.application",app_prod,app_sources,[assets,privacy],{**defaults,
    "PRODUCT_BUNDLE_IDENTIFIER":"com.surfahub.contentplanner","MARKETING_VERSION":"1.0","CURRENT_PROJECT_VERSION":"1",
    "ASSETCATALOG_COMPILER_APPICON_NAME":"AppIcon","ASSETCATALOG_COMPILER_ACCENT_COLOR_NAME":"AccentColor",
    "INFOPLIST_KEY_CFBundleDisplayName":"CreatorFlow","INFOPLIST_KEY_LSApplicationCategoryType":"public.app-category.productivity",
    "INFOPLIST_KEY_UIApplicationSceneManifest_Generation":"YES","INFOPLIST_KEY_UILaunchScreen_Generation":"YES","INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents":"YES",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations":"UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad":"UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight",
    "LD_RUNPATH_SEARCH_PATHS":"$(inherited) @executable_path/Frameworks"},[])
def dependency(name, target_id=app, target_name="ContentPlanner"):
    proxy=obj(name+".proxy","PBXContainerItemProxy",containerPortal=project_id,proxyType=1,remoteGlobalIDString=target_id,remoteInfo=target_name)
    return obj(name+".dependency","PBXTargetDependency",target=target_id,targetProxy=proxy)
unit=target("ContentPlannerTests","com.apple.product-type.bundle.unit-test",unit_prod,[tests_sources[0]],[],{**defaults,
    "PRODUCT_BUNDLE_IDENTIFIER":"com.surfahub.contentplanner.tests","TEST_HOST":"$(BUILT_PRODUCTS_DIR)/ContentPlanner.app/ContentPlanner","BUNDLE_LOADER":"$(TEST_HOST)",
    "LD_RUNPATH_SEARCH_PATHS":"$(inherited) @executable_path/Frameworks @loader_path/Frameworks"},[dependency("unit")])
ui=target("ContentPlannerUITests","com.apple.product-type.bundle.ui-testing",ui_prod,[tests_sources[1]],[],{**defaults,
    "PRODUCT_BUNDLE_IDENTIFIER":"com.surfahub.contentplanner.uitests","TEST_TARGET_NAME":"ContentPlanner",
    "LD_RUNPATH_SEARCH_PATHS":"$(inherited) @executable_path/Frameworks @loader_path/Frameworks"},[dependency("ui")])
mac_settings={"SDKROOT":"macosx","SUPPORTED_PLATFORMS":"macosx","MACOSX_DEPLOYMENT_TARGET":"14.0","TARGETED_DEVICE_FAMILY":"","SUPPORTS_MACCATALYST":"NO"}
mac=target("ContentPlannerMac","com.apple.product-type.application",mac_prod,mac_sources,[assets,privacy],{**defaults,**mac_settings,
    "PRODUCT_MODULE_NAME":"ContentPlanner","PRODUCT_BUNDLE_IDENTIFIER":"com.surfahub.contentplanner.mac",
    "MARKETING_VERSION":"1.0","CURRENT_PROJECT_VERSION":"1","ASSETCATALOG_COMPILER_APPICON_NAME":"MacAppIcon","ASSETCATALOG_COMPILER_ACCENT_COLOR_NAME":"AccentColor",
    "INFOPLIST_KEY_CFBundleDisplayName":"CreatorFlow","INFOPLIST_KEY_LSApplicationCategoryType":"public.app-category.productivity",
    "LD_RUNPATH_SEARCH_PATHS":"$(inherited) @executable_path/../Frameworks"},[])
mac_tests=target("ContentPlannerMacTests","com.apple.product-type.bundle.unit-test",mac_test_prod,[tests_sources[0]],[],{**defaults,**mac_settings,
    "PRODUCT_BUNDLE_IDENTIFIER":"com.surfahub.contentplanner.mac.tests","TEST_HOST":"$(BUILT_PRODUCTS_DIR)/ContentPlannerMac.app/Contents/MacOS/ContentPlannerMac",
    "BUNDLE_LOADER":"$(TEST_HOST)","LD_RUNPATH_SEARCH_PATHS":"$(inherited) @executable_path/../Frameworks @loader_path/../Frameworks"},[dependency("mac.tests",mac,"ContentPlannerMac")])
assert obj("project","PBXProject",attributes={"BuildIndependentTargetsInParallel":1,"LastSwiftUpdateCheck":"2700","LastUpgradeCheck":"2700","TargetAttributes":{app:{"CreatedOnToolsVersion":"27.0"},unit:{"CreatedOnToolsVersion":"27.0","TestTargetID":app},ui:{"CreatedOnToolsVersion":"27.0","TestTargetID":app},mac:{"CreatedOnToolsVersion":"27.0"},mac_tests:{"CreatedOnToolsVersion":"27.0","TestTargetID":mac}}},
    buildConfigurationList=configs("project",common),compatibilityVersion="Xcode 15.0",developmentRegion="en",hasScannedForEncodings=0,knownRegions=["en","Base"],mainGroup=main,productRefGroup=products,projectDirPath="",projectRoot="",targets=[app,unit,ui,mac,mac_tests])==project_id
project.mkdir(exist_ok=True)
(project/"project.pbxproj").write_text("// !$*UTF8*$!\n"+serialize({"archiveVersion":1,"classes":{},"objectVersion":60,"objects":objects,"rootObject":project_id})+"\n")
scheme_dir=project/"xcshareddata"/"xcschemes"
scheme_dir.mkdir(parents=True,exist_ok=True)
def buildable(id,name,suffix):
    return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{id}" BuildableName="{name}{suffix}" BlueprintName="{name}" ReferencedContainer="container:ContentPlanner.xcodeproj" />'
app_ref=buildable(app,"ContentPlanner",".app")
unit_ref=buildable(unit,"ContentPlannerTests",".xctest")
ui_ref=buildable(ui,"ContentPlannerUITests",".xctest")
entries="".join(f'<BuildActionEntry buildForTesting="YES" buildForRunning="{run}" buildForProfiling="{run}" buildForArchiving="{run}" buildForAnalyzing="YES">{r}</BuildActionEntry>' for r,run in [(app_ref,"YES"),(unit_ref,"NO"),(ui_ref,"NO")])
(scheme_dir/"ContentPlanner.xcscheme").write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2700" version="1.7">
  <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>{entries}</BuildActionEntries></BuildAction>
  <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES">
    <Testables><TestableReference skipped="NO" parallelizable="NO">{unit_ref}</TestableReference><TestableReference skipped="NO" parallelizable="NO">{ui_ref}</TestableReference></Testables>
    <MacroExpansion>{app_ref}</MacroExpansion>
  </TestAction>
  <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{app_ref}</BuildableProductRunnable></LaunchAction>
  <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{app_ref}</BuildableProductRunnable></ProfileAction>
  <AnalyzeAction buildConfiguration="Debug" />
  <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES" />
</Scheme>
''')

mac_app_ref=buildable(mac,"ContentPlannerMac",".app")
mac_unit_ref=buildable(mac_tests,"ContentPlannerMacTests",".xctest")
mac_entries="".join(f'<BuildActionEntry buildForTesting="YES" buildForRunning="{run}" buildForProfiling="{run}" buildForArchiving="{run}" buildForAnalyzing="YES">{r}</BuildActionEntry>' for r,run in [(mac_app_ref,"YES"),(mac_unit_ref,"NO")])
mac_scheme=(scheme_dir/"ContentPlanner.xcscheme").read_text().replace(entries,mac_entries).replace(f'<TestableReference skipped="NO" parallelizable="NO">{ui_ref}</TestableReference>','').replace(unit_ref,mac_unit_ref).replace(app_ref,mac_app_ref)
(scheme_dir/"ContentPlannerMac.xcscheme").write_text(mac_scheme)
