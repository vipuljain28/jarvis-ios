require 'json'

package = JSON.parse(File.read(File.join(__dir__, '..', 'package.json')))

Pod::Spec.new do |s|
  s.name           = 'JarvisNativeCamera'
  s.version        = package['version']
  s.summary        = 'Portrait depth and iOS 26 Cinematic capture for Jarvis'
  s.license        = 'MIT'
  s.author         = 'Vipul Jain'
  s.homepage       = 'https://github.com/vipuljain28/jarvis-ios'
  s.platforms      = { :ios => '15.5' }
  s.swift_version  = '5.9'
  s.source         = { git: 'https://github.com/vipuljain28/jarvis-ios' }
  s.static_framework = true
  s.dependency 'ExpoModulesCore'
  s.source_files = '**/*.{swift,h,m,mm}'
end
