# frozen_string_literal: true

lib = File.expand_path('lib', __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
require 'stablecoin_hot_submit/version'

Gem::Specification.new do |spec|
  spec.name = 'stablecoin-hot-submit'
  spec.version = StablecoinHotSubmit::VERSION
  spec.authors = ['stablecoin.hot']
  spec.email = ['support@stablecoin.hot']
  spec.summary = 'Submit listings to the stablecoin.hot directory using an API token.'
  spec.description = 'Ruby SDK for POST https://stablecoin.hot/api/v1/submit. No browser or Turnstile required.'
  spec.homepage = 'https://stablecoin.hot'
  spec.metadata = {
    'homepage_uri' => 'https://stablecoin.hot',
    'source_code_uri' => 'https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot',
    'changelog_uri' => 'https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot/-/tree/master/packages/sdk-ruby',
    'bug_tracker_uri' => 'https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot/-/issues',
    'rubygems_mfa_required' => 'true'
  }
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.0'
  spec.files = Dir['lib/**/*.rb', 'README.md', 'LICENSE']
  spec.require_paths = ['lib']
end
