# Writes WidgetCheck.xcodeproj. Already run; kept so the project can be rebuilt.
# It is apart from Runner.xcodeproj so that nothing of it can reach the App Store.
require 'xcodeproj'
project = Xcodeproj::Project.new(File.join(__dir__, 'WidgetCheck.xcodeproj'))
test = project.new_target(:ui_test_bundle, 'WidgetCheck', :ios, '17.0', nil, :swift)
test.frameworks_build_phase.clear
test.add_file_references([project.main_group.new_file('WidgetGalleryTest.swift')])
test.build_configurations.each do |c|
  c.build_settings.merge!(
    'PRODUCT_BUNDLE_IDENTIFIER' => 'com.dailybible4u.widgetcheck', 'PRODUCT_NAME' => '$(TARGET_NAME)',
    'GENERATE_INFOPLIST_FILE' => 'YES', 'SWIFT_VERSION' => '5.0', 'TARGETED_DEVICE_FAMILY' => '1')
end
project.save
scheme = Xcodeproj::XCScheme.new
scheme.add_test_target(test)
scheme.save_as(project.path, 'WidgetCheck', true)
