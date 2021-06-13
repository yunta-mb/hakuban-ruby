# frozen_string_literal: true

require_relative "lib/hakuban/version"

Gem::Specification.new do |spec|
  spec.name          = "hakuban"
  spec.version       = Hakuban::VERSION
  spec.authors       = ["yunta"]
  spec.email         = ["maciej.blomberg@mikoton.com"]

  spec.summary       = "Ruby binding for Hakuban library"
  spec.description   = "Ruby binding for convenient data-object sharing library - Hakuban."
  spec.homepage      = "https://gitlab.com/yunta/hakuban-ruby"
  spec.license       = "MIT"
  spec.required_ruby_version = Gem::Requirement.new(">= 2.4.0")

  #spec.metadata["allowed_push_host"] = "TODO: Set to 'http://mygemserver.com'"

  #spec.metadata["homepage_uri"] = spec.homepage
  #spec.metadata["source_code_uri"] = "https://gitlab.com/yunta/hakuban-ruby"
  #spec.metadata["changelog_uri"] = "TODO: Put your gem's CHANGELOG.md URL here."

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    `git ls-files -z`.split("\x0").reject { |f| f.match(%r{\A(?:test|spec|features)/}) }
  end
  #spec.bindir        = "exe"
  #spec.executables   = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  spec.add_development_dependency "rspec", "~>3.10"
  spec.add_dependency "ffi", "~>1.15"
  spec.add_dependency "msgpack", "~>1.4"
  spec.add_dependency "json", "~>2.5"
end
