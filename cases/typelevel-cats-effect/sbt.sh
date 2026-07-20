#!/usr/bin/env bash

prepare_command sbt -batch -no-colors exampleJVM/compile

COMMAND_TIMEOUT=30s compare_command example-run sbt -batch -no-colors exampleJVM/run
assert_command_status "example run reaches timeout" 124
assert_both_outputs_contain "example startup output preserved" "started"
