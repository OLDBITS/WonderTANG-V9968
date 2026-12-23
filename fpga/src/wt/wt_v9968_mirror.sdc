# WonderTANG V9968 mirror. Same exceptions as HRA's project, new clock tree.
create_clock -name clk27m -period 37.037037 [get_ports {clk27m}]
create_generated_clock -name clk85m  -source [get_ports {clk27m}] -master_clock clk27m -multiply_by 16 -divide_by 5 [get_nets {clk85m}]
create_generated_clock -name clk42m  -source [get_nets {clk85m}] -master_clock clk85m -divide_by 2 [get_nets {clk42m}]
create_generated_clock -name clk143m -source [get_nets {clk85m}] -master_clock clk85m -multiply_by 37 -divide_by 15 [get_nets {clk143m}]
create_generated_clock -name clk28m  -source [get_nets {clk85m}] -master_clock clk85m -multiply_by 37 -divide_by 75 [get_nets {clk28m}]
# geo3d: setup margin for the unmodelled CLKOUTD divider delay
set_clock_uncertainty 0.5 -setup -from [get_clocks {clk85m}] -to [get_clocks {clk42m}]
set_clock_uncertainty 0.5 -setup -from [get_clocks {clk42m}] -to [get_clocks {clk85m}]
set_clock_uncertainty 0.5 -hold -from [get_clocks {clk85m}] -to [get_clocks {clk42m}]
# HDMI side is asynchronous to the core (separate PLL)
set_clock_groups -asynchronous -group [get_clocks {clk143m}] -group [get_clocks {clk42m}]
set_clock_groups -asynchronous -group [get_clocks {clk143m}] -group [get_clocks {clk85m}]
set_clock_groups -asynchronous -group [get_clocks {clk28m}] -group [get_clocks {clk85m}]
# HDMI FIFO: bound the transfer delay below each source period (Gray pointers)
set_max_delay -from [get_clocks {clk42m}] -to [get_clocks {clk28m}] 18.0
set_max_delay -from [get_clocks {clk28m}] -to [get_clocks {clk42m}] 20.0
set_false_path -hold -from [get_clocks {clk42m}] -to [get_clocks {clk28m}]
set_false_path -hold -from [get_clocks {clk28m}] -to [get_clocks {clk42m}]
# reserve on the core clock 
set_clock_uncertainty 0.35 -setup -from [get_clocks {clk85m}] -to [get_clocks {clk85m}]
