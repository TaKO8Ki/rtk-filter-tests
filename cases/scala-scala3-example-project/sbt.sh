#!/usr/bin/env bash

prepare_command sbt -batch -no-colors compile

compare_command example-run sbt -batch -no-colors run
assert_command_status "example run succeeds" 0
assert_both_outputs_contain "example application output preserved" "Trait Params example:"
