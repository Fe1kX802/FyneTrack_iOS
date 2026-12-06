require "xcodeproj"

project_path = ARGV.fetch(0)
package_url = "https://github.com/Jakubantalik/Libraries.dev"
package_revision = "a1b5bde2fb00fcecc4143f0f1d516f3bb5e5759a"
product_name = "DistortionWavesKit"
source_path = "FyneTrack/WaveModeSelector.swift"

project = Xcodeproj::Project.open(project_path)
target = project.targets.find { |item| item.name == "FyneTrack" }
abort "FyneTrack target was not found in #{project_path}" unless target

package = project.root_object.package_references.find do |reference|
  reference.repositoryURL == package_url
end

unless package
  package = project.new(Xcodeproj::Project::Object::XCRemoteSwiftPackageReference)
  package.repositoryURL = package_url
  package.requirement = {
    "kind" => "revision",
    "revision" => package_revision
  }
  project.root_object.package_references << package
end

unless target.package_product_dependencies.any? { |dependency| dependency.product_name == product_name }
  dependency = project.new(Xcodeproj::Project::Object::XCSwiftPackageProductDependency)
  dependency.package = package
  dependency.product_name = product_name
  target.package_product_dependencies << dependency

  build_file = project.new(Xcodeproj::Project::Object::PBXBuildFile)
  build_file.product_ref = dependency
  target.frameworks_build_phase.files << build_file
end

source_ref = project.files.find do |file|
  file.path == source_path || file.real_path.to_s.end_with?("/#{source_path}")
end

unless source_ref
  source_ref = project.main_group.new_file(source_path)
end

unless target.source_build_phase.files_references.include?(source_ref)
  target.source_build_phase.add_file_reference(source_ref)
end

project.save
puts "Linked #{product_name} at #{package_revision} and registered #{source_path}."
