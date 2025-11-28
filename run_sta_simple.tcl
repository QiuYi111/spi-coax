# Simplified STA Analysis without liberty files
# Using OpenSTA 2.7.0

# Read the synthesized design
read_verilog cdr_16x_production_ready_synth.v

# Link the design
link_design cdr_16x_production_ready

# Create basic clock constraint
create_clock clk_link -period 5.0 -waveform {0 2.5}

# Set basic input/output delays
set_input_delay 0.5 -clock clk_link [get_ports manch_in]
set_input_delay 0.5 -clock clk_link [get_ports rst_n]
set_output_delay 0.5 -clock clk_link [get_ports bit_out]
set_output_delay 0.5 -clock clk_link [get_ports bit_valid]
set_output_delay 0.5 -clock clk_link [get_ports locked]
set_output_delay 0.5 -clock clk_link [get_ports phase_offset*]
set_output_delay 0.5 -clock clk_link [get_ports lock_strength*]

# Set clock uncertainty
set_clock_uncertainty 0.1 [get_clocks clk_link]

# Initialize timing analysis
initialize_timing

# Generate reports
echo "========================================"
echo "SIMPLIFIED STA ANALYSIS REPORT"
echo "========================================"

# Report timing summary
echo "Timing Summary:"
echo "---------------"
report_timing_summary

# Report worst case slack
echo ""
echo "Worst Case Slack:"
echo "-----------------"
report_worst_slack -max_paths 5

# Report critical paths
echo ""
echo "Critical Paths (Setup):"
echo "------------------------"
report_checks -path_delay max -max_paths 5

echo ""
echo "Critical Paths (Hold):"
echo "-----------------------"
report_checks -path_delay min -max_paths 5

# Design statistics
echo ""
echo "Design Statistics:"
echo "------------------"
set num_cells [llength [get_cells]]
set num_seq [llength [get_cells -filter {is_sequential}]]
set num_comb [expr {$num_cells - $num_seq}]
echo "Total cells: $num_cells"
echo "Sequential cells: $num_seq"
echo "Combinational cells: $num_comb"

# Port analysis
echo ""
echo "Port Analysis:"
echo "---------------"
set num_inputs [llength [get_ports -filter {direction == in}]]
set num_outputs [llength [get_ports -filter {direction == out}]]
echo "Input ports: $num_inputs"
echo "Output ports: $num_outputs"

# Clock analysis
echo ""
echo "Clock Information:"
echo "------------------"
report_clocks

# Check timing closure
set worst_slack [get_property [get_timing_paths -max_paths 1] slack]
echo ""
echo "Timing Closure Status:"
echo "--------------------"
if {[info exists worst_slack]} {
    if {$worst_slack >= 0} {
        echo "✅ TIMING MET - No violations found"
        echo "   Worst slack: $worst_slack ns"
        echo "   Clock period: 5.0 ns (200MHz)"
        echo "   Maximum frequency: 200MHz"
    } else {
        echo "❌ TIMING VIOLATION"
        echo "   Worst slack: $worst_slack ns"
        echo "   Clock period: 5.0 ns (200MHz)"
        set max_freq [expr {5.0 - $worst_slack}]
        echo "   Maximum achievable frequency: [expr {$max_freq * 200.0 / 5.0}] MHz"
    }
} else {
    echo "⚠️  Cannot determine worst slack - no paths found"
}

echo ""
echo "========================================"
echo "STA ANALYSIS COMPLETE"
echo "========================================"