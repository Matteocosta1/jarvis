# Il progetto del robot dell'orologio (solo un test di interfaccia, senza app sua): si rifà a ogni giro. Uso: ruby progetto-polso.rb <cartella>
require 'xcodeproj'
dove = ARGV[0]
p = Xcodeproj::Project.new(File.join(dove, 'DitoPolso.xcodeproj'))
t = p.new_target(:ui_test_bundle, 'DitoPolso', :watchos, '10.0', nil, :objc)
g = p.main_group.new_group('Robot')
t.add_file_references([g.new_file(File.expand_path('DitoPolso.m', __dir__))])
t.build_configurations.each do |c|
  c.build_settings.merge!(
    'PRODUCT_BUNDLE_IDENTIFIER' => 'it.discosizer.ditopolso', 'PRODUCT_NAME' => 'DitoPolso', 'GENERATE_INFOPLIST_FILE' => 'YES',
    'CODE_SIGN_STYLE' => 'Manual', 'CODE_SIGN_IDENTITY' => '-', 'CODE_SIGN_IDENTITY[sdk=watchsimulator*]' => '-', 'DEVELOPMENT_TEAM' => '',
    'SDKROOT' => 'watchos', 'SUPPORTED_PLATFORMS' => 'watchsimulator watchos', 'TARGETED_DEVICE_FAMILY' => '4', 'CLANG_ENABLE_OBJC_ARC' => 'YES',
    'CLANG_ENABLE_MODULES' => 'YES', 'USES_XCTRUNNER' => 'YES', 'ONLY_ACTIVE_ARCH' => 'YES', 'WATCHOS_DEPLOYMENT_TARGET' => '10.0',
    'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@loader_path/Frameworks']
  )
end
p.save
s = Xcodeproj::XCScheme.new
s.add_test_target(t)
s.save_as(p.path, 'DitoPolso', true)
puts "progetto fatto: #{p.path}"
