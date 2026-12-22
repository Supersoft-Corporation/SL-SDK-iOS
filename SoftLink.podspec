Pod::Spec.new do |s|
  s.name                  = 'SoftLink'
  s.version               = '0.0.1'
  s.summary                = 'SoftLink iOS SDK for deep linking and install attribution.'
  s.homepage               = 'https://supersoftlink.com'
  s.license                = { :type => 'Proprietary' }
  s.author                 = { 'SuperSoft' => 'support@supersoftcorporation.com' }
  s.source                 = { :git => 'https://github.com/supersoft/SL-SDK-iOS.git', :tag => s.version.to_s }
  s.ios.deployment_target  = '15.0'
  s.swift_version          = '5.7'
  s.source_files           = 'Sources/SoftLink/**/*.swift'
  s.frameworks             = 'Foundation', 'UIKit', 'AdSupport', 'AppTrackingTransparency', 'StoreKit', 'CryptoKit'
end