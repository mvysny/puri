# frozen_string_literal: true

require 'json'
require 'securerandom'
require 'zeitwerk'

# A Siri-style desktop assistant on pikuri. Four namespaces share one loader: {Puri::Core}, the
# backend; {Puri::Setup}, what Puri needs and its settings; {Puri::Desktop}, the GTK4 UI;
# {Puri::Protocol}, the messages between them. Only `exe/puri` knows both sides.
#
# Requiring this file sets the loader up but loads nothing, so a process may load Core and
# Protocol without GTK. Desktop's windows subclass Adw's at load time, so whoever loads Desktop
# calls {require_gtk} first.
module Puri
  # @return [Zeitwerk::Loader] the one loader, rooted at lib/
  LOADER = Zeitwerk::Loader.for_gem
  LOADER.setup

  # What every request to OpenStreetMap's services and tile servers sends, whose terms want the
  # app named, with a contact. libshumate 1.6 still sends its own on tiles (`R_shumate`).
  #
  # @return [String]
  USER_AGENT = 'Puri (+https://github.com/mvysny/puri)'

  # The setup that is also the doctor, in this checkout, which Puri always runs from: what an error
  # names when the fix is a download or a step of the install ({Setup}).
  #
  # @return [String]
  SETUP = File.expand_path('../bin/setup', __dir__)

  # @return [Boolean] whether Puri runs as a Flatpak, whose sandbox has this file at its root: the
  #   host's commands and GNOME's settings are then out of reach
  def self.flatpak? = File.exist?('/.flatpak-info')

  # Loads GTK4, libadwaita and libshumate, the map widget. Neither of the last two has a Ruby
  # package, so each comes through GObject Introspection, which is not a Zeitwerk-shaped file.
  # Safe to call twice.
  #
  # `require 'gtk4'` runs `gtk_init`, so `GDK_BACKEND` and the display must already be in the
  # environment.
  #
  # @return [void]
  # @raise [LoadError] when the GTK4 binding (apt's `ruby-gtk4`, Fedora's `rubygem-gtk4`), or the
  #   typelib of libadwaita or libshumate (apt's `gir1.2-adw-1`, `gir1.2-shumate-1.0`), is missing
  def self.require_gtk
    specs = distro_gem_specs
    # gio2 requires fiddle without declaring it, and since Ruby 4.0 fiddle is a bundled gem, which
    # Bundler hides too.
    add_distro_gem('fiddle', specs)
    add_distro_gem('gtk4', specs)
    require 'gtk4'
    introspect('Adw', '1')
    return if introspect('Shumate', '1.0')

    Shumate.set_user_agent(USER_AGENT)
  end

  # @param namespace [String] a typelib's, and the module it loads into
  # @param version [String]
  # @return [Boolean] whether it was loaded already
  # @raise [LoadError] when the typelib isn't installed: Ruby-GNOME's `RepositoryError` is one
  def self.introspect(namespace, version)
    return true if Object.const_defined?(namespace)

    GObjectIntrospection::Repository.default.require(namespace, version)
    GObjectIntrospection::Loader.load(namespace, Object.const_set(namespace, Module.new))
    false
  end

  # Appends the distro's +name+ gem and its runtime dependencies to the load path, so Bundler, which
  # hides every gem not in the lockfile, can't hide them.
  #
  # Only the gem layout needs it: Fedora installs every Ruby package as a gem in `/usr/share/gems`,
  # and Ubuntu 26.10's ruby-cairo goes into `/usr/lib/*/rubygems-integration/`, both otherwise
  # unreachable, while a package still in `vendor_ruby` has nothing at its gemspec's paths and adds
  # nothing. Appended, so a bundled gem of the same name still wins.
  #
  # @param name [String] the gem, e.g. `gtk4`
  # @param specs [Hash{String => Gem::Specification}] from {distro_gem_specs}
  # @param seen [Array<String>] the gems already visited
  # @return [void]
  def self.add_distro_gem(name, specs, seen = [])
    spec = specs[name]
    return if spec.nil? || seen.include?(name)

    seen << name
    spec.full_require_paths.each do |dir|
      $LOAD_PATH << dir if File.directory?(dir) && !$LOAD_PATH.include?(dir)
    end
    spec.runtime_dependencies.each { |dep| add_distro_gem(dep.name, specs, seen) }
  end

  # Under Bundler `Gem.path` is the bundle alone, but `Gem.default_path` still lists the distro's
  # folders: Debian's `rubygems-integration` ones, Fedora's `/usr/share/gems`, and in the Flatpak, whose
  # manifest installs GTK's gems into Ruby's own, `/app/lib/ruby/gems`.
  #
  # @return [Hash{String => Gem::Specification}] the distro's newest gemspec of each name
  def self.distro_gem_specs
    Gem.default_path.grep(%r{rubygems-integration|\A/usr/share/gems\z|\A/app/})
       .flat_map { |dir| Dir[File.join(dir, 'specifications', '*.gemspec')] }
       .filter_map { |file| Gem::Specification.load(file) }
       .group_by(&:name).transform_values { |all| all.max_by(&:version) }
  end
  private_class_method :introspect, :add_distro_gem, :distro_gem_specs
end
