#!/usr/bin/env ruby
# frozen_string_literal: true

require "yaml"

filter = ARGV.fetch(0) do
  warn "usage: scripts/catalog.rb FILTER"
  exit 2
end

unless filter.match?(/\A[a-z0-9][a-z0-9-]*\z/)
  warn "invalid filter name: #{filter}"
  exit 2
end

catalog_path = ENV.fetch(
  "RTK_FILTER_CATALOG",
  File.expand_path("../catalog.yaml", __dir__)
)
catalog = YAML.safe_load(File.read(catalog_path), aliases: false)

unless catalog.is_a?(Hash) && catalog["version"] == 1
  abort "catalog must be a mapping with version: 1"
end

repositories = catalog["repositories"]
abort "catalog repositories must be a mapping" unless repositories.is_a?(Hash)

matches = 0
repositories.each do |id, config|
  unless id.match?(/\A[a-z0-9][a-z0-9-]*\z/)
    abort "invalid repository id: #{id}"
  end
  abort "#{id} must be a mapping" unless config.is_a?(Hash)

  url = config["url"]
  revision = config["revision"]
  filters = config["filters"]
  abort "#{id}.url must be a string" unless url.is_a?(String)
  abort "#{id}.revision must be a pinned commit" unless revision.is_a?(String) && revision.match?(/\A[0-9a-f]{40}\z/)
  abort "#{id}.filters must be a string list" unless filters.is_a?(Array) && filters.all? { |item| item.is_a?(String) }

  next unless filters.include?(filter)

  puts [id, url, revision].join("\t")
  matches += 1
end

abort "no repositories target filter: #{filter}" if matches.zero?
