# Il progetto del robot (solo un test di interfaccia, senza app sua): si rifà a ogni giro. Uso: ruby progetto.rb <cartella>
require 'xcodeproj'
dove = ARGV[0]
p = Xcodeproj::Project.new(File.join(dove, 'Dito.xcodeproj'))
t = p.new_target(:ui_test_bundle, 'Dito', :ios, '17.0', nil, :objc)
g = p.main_group.new_group('Robot')
t.add_file_references([g.new_file(File.expand_path('DitoRobot.m', __dir__))])
t.build_configurations.each do |c|
  c.build_settings.merge!(
    'PRODUCT_BUNDLE_IDENTIFIER' => 'it.discosizer.dito', 'PRODUCT_NAME' => 'Dito', 'GENERATE_INFOPLIST_FILE' => 'YES',
    'CODE_SIGN_STYLE' => 'Manual', 'CODE_SIGN_IDENTITY' => '-', 'CODE_SIGN_IDENTITY[sdk=iphonesimulator*]' => '-', 'DEVELOPMENT_TEAM' => '',
    'SDKROOT' => 'iphoneos', 'SUPPORTED_PLATFORMS' => 'iphonesimulator iphoneos', 'TARGETED_DEVICE_FAMILY' => '1,2', 'CLANG_ENABLE_OBJC_ARC' => 'YES',
    'CLANG_ENABLE_MODULES' => 'YES', 'USES_XCTRUNNER' => 'YES', 'ONLY_ACTIVE_ARCH' => 'YES', 'IPHONEOS_DEPLOYMENT_TARGET' => '17.0',
    'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@loader_path/Frameworks']
  )
end
p.save
s = Xcodeproj::XCScheme.new
s.add_test_target(t)
s.save_as(p.path, 'Dito', true)
puts "progetto fatto: #{p.path}"
