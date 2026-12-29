# Adds the widget extension to the Xcode project. Already run; kept so the target can be rebuilt.
require 'xcodeproj'
project = Xcodeproj::Project.open(File.expand_path('../ios/Runner.xcodeproj', __dir__))
abort 'already added' if project.targets.any? { |t| t.name == 'VerseWidgetExtension' }
app = project.targets.find { |t| t.name == 'Runner' }
bundle = app.build_configurations.first.build_settings['PRODUCT_BUNDLE_IDENTIFIER']
ext = project.new_target(:app_extension, 'VerseWidgetExtension', :ios, '17.0', nil, :swift)
group = project.main_group.new_group('VerseWidget', 'VerseWidget')
ext.add_file_references([group.new_file('VerseWidget.swift')])
ext.add_resources([group.new_file('verses.json'), group.new_file('whole.jsonl'), group.new_file('PrivacyInfo.xcprivacy')])
app.add_resources([project.main_group['Runner'].new_file('PrivacyInfo.xcprivacy')])
group.new_file('Info.plist'); group.new_file('VerseWidget.entitlements')
project.main_group['Runner'].new_file('Runner.entitlements')
refs = project.files
ext.build_configurations.each do |c|
  c.base_configuration_reference = refs.find { |f| f.path.to_s.end_with?(c.name == 'Debug' ? 'Debug.xcconfig' : 'Release.xcconfig') }
  c.build_settings.merge!(
    'PRODUCT_BUNDLE_IDENTIFIER' => "#{bundle}.VerseWidget", 'PRODUCT_NAME' => '$(TARGET_NAME)',
    'INFOPLIST_FILE' => 'VerseWidget/Info.plist', 'GENERATE_INFOPLIST_FILE' => 'NO',
    'CODE_SIGN_ENTITLEMENTS' => 'VerseWidget/VerseWidget.entitlements', 'CODE_SIGN_STYLE' => 'Automatic',
    'SWIFT_VERSION' => '5.0', 'IPHONEOS_DEPLOYMENT_TARGET' => '17.0', 'TARGETED_DEVICE_FAMILY' => '1',
    'APPLICATION_EXTENSION_API_ONLY' => 'YES', 'SKIP_INSTALL' => 'YES', 'ENABLE_BITCODE' => 'NO',
    'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks'])
end
(project.build_configurations + app.build_configurations).each { |c| c.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '17.0' if c.build_settings.key?('IPHONEOS_DEPLOYMENT_TARGET') }
app.build_configurations.each { |c| c.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'Runner/Runner.entitlements' }
app.add_dependency(ext)
embed = app.new_copy_files_build_phase('Embed Foundation Extensions')
embed.symbol_dst_subfolder_spec = :plug_ins
embed.add_file_reference(ext.product_reference).settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
# Flutter's "Thin Binary" script must run after the extension is embedded, or Xcode reports a cycle.
thin = app.build_phases.index { |p| p.display_name == 'Thin Binary' }
app.build_phases.move(embed, thin)
project.save
puts bundle, app.build_phases.map(&:display_name), project.targets.map(&:name)
