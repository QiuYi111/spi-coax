// Static Timing Analysis Constraints for SPI-Coax CDR
// Target: Lattice ECP5 FPGA

# Read technology library (ECP5)
# Note: In a real production environment, you would use the actual ECP5 liberty file
# For now, we'll use generic timing parameters

# Create clock constraint
create_clock clk_link -period 5.0 -waveform {0 2.5}

# Set input delay constraints (based on 200MHz clock period)
set_input_delay 1.0 -clock clk_link [get_ports manch_in]
set_input_delay 0.5 -clock clk_link [get_ports rst_n]

# Set output delay constraints
set_output_delay 1.0 -clock clk_link [get_ports bit_out]
set_output_delay 1.0 -clock clk_link [get_ports bit_valid]
set_output_delay 1.0 -clock clk_link [get_ports locked]
set_output_delay 1.0 -clock clk_link [get_ports phase_offset*]
set_output_delay 1.0 -clock clk_link [get_ports lock_strength*]

# Set load capacitance (typical for ECP5)
set_load 0.05 [get_ports bit_out]
set_load 0.05 [get_ports bit_valid]
set_load 0.05 [get_ports locked]

# Set transition time constraints
set_max_transition 0.3 [get_ports bit_out]
set_max_transition 0.3 [get_ports bit_valid]

# Clock uncertainty (jitter and skew)
set_clock_uncertainty 0.1 [get_clocks clk_link]

# Generate timing reports
report_checks -path_delay max -max_paths 10 -format full > cdr_max_paths.rpt
report_checks -path_delay min -max_paths 10 -format full > cdr_min_paths.rpt

# Report clock domain analysis
report_clocks > cdr_clocks.rpt

# Report timing summary
report_timing_summary > cdr_timing_summary.rpt

# Report constraint violations
report_constraint_violations > cdr_violations.rpt