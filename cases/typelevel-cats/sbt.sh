#!/usr/bin/env bash

prepare_command sbt -batch -no-colors update

compare_command kernel-compile sbt -batch -no-colors kernelJVM/compile
assert_sbt_compile_summary "kernel compile summary parsed"

compare_command kernel-laws sbt -batch -no-colors kernelLawsJVM/test
assert_sbt_test_summary "kernel-laws munit summary parsed"

echo "Filtered cats output:"
cat "$FILTERED_LOG"
