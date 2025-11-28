# STA Analysis Script for SPI-Coax CDR
# Using OpenSTA 2.7.0

# Read the basic timing library
read_liberty basic_timing.lib

# Read the synthesized design
read_verilog cdr_16x_production_ready_synth.v

# Link the design
link_design cdr_16x_production_ready

# Read SDC constraints
source constraints_cdr.sdc

# Initialize timing analysis
initialize_timing

# Report timing information
echo "========================================"
echo "TIMING ANALYSIS REPORT"
echo "========================================"

# Report worst case paths (setup)
echo "Setup Time Violations (Worst 10 paths):"
echo "-------------------------------------------"
report_checks -path_delay max -max_paths 10 -format full

echo ""
echo "Hold Time Violations (Worst 10 paths):"
echo "----------------------------------------"
report_checks -path_delay min -max_paths 10 -format full

# Report timing summary
echo ""
echo "Timing Summary:"
echo "---------------"
report_timing_summary

# Report clock information
echo ""
echo "Clock Information:"
echo "------------------"
report_clocks

# Report worst case slack
echo ""
echo "Worst Case Slack:"
echo "-----------------"
report_worst_slack -max_paths 5

# Report constraint violations
echo ""
echo "Constraint Violations:"
echo "----------------------"
report_constraint_violations

# Generate useful statistics
echo ""
echo "Design Statistics:"
echo "------------------"
set num_cells [llength [get_cells -filter {is_sequential}]]
set num_comb [llength [get_cells -filter {!is_sequential}]]
echo "Sequential cells: $num_cells"
echo "Combinational cells: $num_comb"

# Check timing closure
set worst_slack [get_property [get_timing_paths -max_paths 1] slack]
echo ""
echo "Timing Closure Status:"
echo "--------------------"
if {$worst_slack >= 0} {
    echo "✅ TIMING MET - No violations found"
    echo "   Worst slack: $worst_slack ns"
} else {
    echo "❌ TIMING VIOLATION"
    echo "   Worst slack: $worst_slack ns"
}

# Report path analysis
echo ""
echo "Critical Path Analysis:"
echo "----------------------"
report_path_delay -max_paths 3 -sort_by slack

# Additional analysis for clock frequency
set clock_period [get_property [get_clocks clk_link] period]
set max_freq [expr 1000.0 / $clock_period]
echo ""
echo "Clock Frequency Analysis:"
echo "-------------------------"
echo "Clock period: $clock_period ns"
echo "Maximum frequency: $max_freq MHz"

echo ""
echo "========================================"
echo "STA ANALYSIS COMPLETE"
echo "========================================"