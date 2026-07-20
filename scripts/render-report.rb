#!/usr/bin/env ruby
# frozen_string_literal: true

filter = ENV.fetch("FILTER")
revision = ENV.fetch("RTK_REVISION", "unknown")
contract_result = ENV.fetch("CONTRACT_JOB_RESULT", "unknown")
projects_result = ENV.fetch("PROJECTS_JOB_RESULT", "unknown")
roots = ARGV

def emit_log(title, path)
  puts "## #{title}"
  puts
  unless path
    puts "No log was produced."
    puts
    return
  end

  puts "Source: `#{path}`"
  puts
  puts "```text"
  puts File.read(path).rstrip
  puts "```"
  puts
end

files = roots.flat_map { |root| Dir.glob(File.join(root, "**", "*")) }
             .select { |path| File.file?(path) }
contract_root = roots.first
contract_log = files.find do |path|
  path.start_with?("#{contract_root}/") && File.basename(path) == "summary.log"
end
project_logs = files.select do |path|
  roots.drop(1).any? { |root| path.start_with?("#{root}/") } &&
    path.end_with?("/summary.log")
end.sort

puts "# RTK filter verification report"
puts
puts "| Field | Value |"
puts "| --- | --- |"
puts "| Filter | `#{filter}` |"
puts "| RTK revision | `#{revision}` |"
puts "| Command-contract job | `#{contract_result}` |"
puts "| Real-project job | `#{projects_result}` |"
puts

emit_log("Command contract", contract_log)
if project_logs.empty?
  emit_log("Real projects", nil)
else
  project_logs.each do |path|
    project = File.basename(File.dirname(path))
    emit_log("Project: #{project}", path)
  end
end

puts "Raw native and filtered logs are included in the report artifact."
