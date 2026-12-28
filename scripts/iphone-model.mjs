// Generate a device-only variant, leaving personal signing and simulator builds intact.
import {execFileSync} from 'node:child_process'
import {mkdirSync, writeFileSync, realpathSync} from 'node:fs'

const project = JSON.parse(execFileSync('plutil', ['-convert', 'json', '-o', '-', 'duolingua.xcodeproj/project.pbxproj']))
const objects = project.objects
const target = Object.values(objects).find(o => o.isa === 'PBXNativeTarget')
const root = objects[objects[project.rootObject].mainGroup]
for (const item of Object.values(objects)) {
  if (item.isa === 'PBXFileReference' && item.sourceTree === 'SOURCE_ROOT') {
    item.path = realpathSync(item.path)
    item.sourceTree = '<absolute>'
  }
}
let next = 0
function add(item) {
  const id = 'A1'.padEnd(20,'0') + String(++next).padStart(4,'0')
  objects[id] = item
  return id
}
function include(path, type, phase) {
  const fileRef = add({isa:'PBXFileReference', path:realpathSync(path), sourceTree:'<absolute>', lastKnownFileType:type})
  root.children.push(fileRef)
  const build = target.buildPhases.map(id => objects[id]).find(o => o.isa === phase)
  build.files.push(add({isa:'PBXBuildFile', fileRef}))
  return fileRef
}
const folder = realpathSync('.desktop-build/iphone-llama/build-apple/llama.xcframework/ios-arm64')
include('macos/hy-mt.swift', 'sourcecode.swift', 'PBXSourcesBuildPhase')
include(process.env.HY_MT_MODEL, 'file', 'PBXResourcesBuildPhase')
const fileRef = include(folder+'/llama.framework', 'wrapper.framework', 'PBXFrameworksBuildPhase')
const embed = add({isa:'PBXBuildFile', fileRef, settings:{ATTRIBUTES:['CodeSignOnCopy','RemoveHeadersOnCopy']}})
target.buildPhases.push(add({isa:'PBXCopyFilesBuildPhase', name:'Embed Frameworks', dstSubfolderSpec:10,
  dstPath:'', buildActionMask:2147483647, runOnlyForDeploymentPostprocessing:0, files:[embed]}))
for (const id of objects[target.buildConfigurationList].buildConfigurations) {
  Object.assign(objects[id].buildSettings, {
    SWIFT_ACTIVE_COMPILATION_CONDITIONS:'$(inherited) HY_MT',
    FRAMEWORK_SEARCH_PATHS:['$(inherited)',folder],
    LD_RUNPATH_SEARCH_PATHS:['$(inherited)','@executable_path/Frameworks']
  })
}
const destination = '.desktop-build/duolingua.xcodeproj'
mkdirSync(destination,{recursive:true})
writeFileSync(destination+'/project.pbxproj', JSON.stringify(project))
