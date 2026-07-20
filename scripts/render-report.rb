#!/usr/bin/env ruby
# frozen_string_literal: true

require "cgi"

PER_LOG_PREVIEW_LIMIT = 12_000
TOTAL_OUTPUT_PREVIEW_LIMIT = 40_000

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

def excerpt(content, limit)
  return [content, 0] if content.length <= limit

  head_size = limit / 2
  tail_size = limit - head_size
  [content[0, head_size] + content[-tail_size, tail_size], content.length - limit]
end

def emit_collapsible_output(title, path, remaining_budget)
  return remaining_budget unless path && File.file?(path)

  content = File.read(path, invalid: :replace, undef: :replace, replace: "�").rstrip
  limit = [PER_LOG_PREVIEW_LIMIT, remaining_budget].min
  preview, omitted = excerpt(content, limit)

  puts "<details>"
  puts "<summary>#{CGI.escapeHTML(title)}</summary>"
  puts
  if limit.zero?
    puts "Output preview omitted because the report size limit was reached."
  else
    puts "<pre>#{CGI.escapeHTML(preview)}</pre>"
    puts
    puts "_#{omitted} characters omitted; see the report artifact for the full log._" if omitted.positive?
  end
  puts
  puts "</details>"
  puts

  remaining_budget - preview.length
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
  output_budget = TOTAL_OUTPUT_PREVIEW_LIMIT
  project_logs.each do |path|
    project = File.basename(File.dirname(path))
    emit_log("Project: #{project}", path)
    native_logs = Dir.glob(File.join(File.dirname(path), "*-native.log"))
                     .reject { |log| File.basename(log) == "prepare-native.log" }
                     .sort
    native_logs.each do |native_log|
      case_id = File.basename(native_log, "-native.log")
      filtered_log = File.join(File.dirname(path), "#{case_id}-filtered.log")
      output_budget = emit_collapsible_output(
        "#{case_id}: native SBT output",
        native_log,
        output_budget
      )
      output_budget = emit_collapsible_output(
        "#{case_id}: RTK-filtered output",
        filtered_log,
        output_budget
      )
    end
  end
end

puts "Raw native and filtered logs are included in the report artifact."
