# Yosys Synthesis Script for SPI-Coax CDR
# Target: Lattice ECP5 FPGA

# Read the production CDR module
read_verilog rtl/cdr/cdr_16x_production_ready.v

# Synthesize to generic gates
hierarchy -check -top cdr_16x_production_ready

# Optimize logic
proc

# Technology mapping for ECP5 (using generic mapping for now)
# In production, you would use ECP5-specific cell libraries
techmap

# Generic logic optimization
opt

# Final optimization
opt_clean

# Write synthesized netlist
write_verilog cdr_16x_production_ready_synth.v

# Write JSON for analysis
write_json cdr_16x_production_ready_synth.json

# Print statistics
stat