Pod::Spec.new do |s|
  s.name             = 'c2c_calendar'
  s.version          = '0.0.1'
  s.summary          = 'Apple Calendar (EventKit) bridge for C2C.'
  s.homepage         = 'https://github.com/newids/copy-to-calendar'
  s.license          = { :type => 'Proprietary' }
  s.author           = 'C2C'
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*.swift'
  s.frameworks       = 'EventKit'
  s.ios.dependency 'Flutter'
  s.osx.dependency 'FlutterMacOS'
  s.ios.deployment_target = '15.0'
  s.osx.deployment_target = '12.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version = '5.0'
end
