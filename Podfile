platform :ios, '15.0'

target 'ZdravSouz' do
  # Comment the next line if you don't want to use dynamic frameworks
  use_frameworks!

  # Pods for ZdravSouz
	pod 'FirebaseCore'
	pod 'Firebase/Storage'
	pod 'Firebase/Auth'
	pod 'Firebase/Firestore'
	pod 'Firebase/Database'
	pod 'Firebase/RemoteConfig'
	pod 'Firebase/Analytics'
	pod 'Firebase/Messaging' 

  target 'ZdravSouzTests' do
    inherit! :search_paths
    # Pods for testing
  end

  target 'ZdravSouzUITests' do
    # Pods for testing
  end

end

post_install do |installer|
  installer.pods_project.build_configurations.each do |config|
    config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
  end

  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
    end
  end
end
