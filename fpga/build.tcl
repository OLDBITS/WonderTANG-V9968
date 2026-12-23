# Usage: gw_sh.exe build.tcl   (run it inside the fpga folder)
set_device -name GW2AR-18C GW2AR-LV18QN88C8/I7
foreach f [lsort [glob src/hra/*/*.v]] { add_file $f }
add_file src/hra/hdmi_tx/hdmi_tx_gw_patched.vhd
add_file src/wt/msx_slot_wt_mirror.v
add_file src/wt/wt_clocks.v
add_file src/wt/wt_frame_sync.v
add_file src/wt/wt_diag.v
add_file src/wt/wt_v9968_mirror.v
add_file src/wt/wt_v9968_mirror.cst
add_file src/wt/wt_v9968_mirror.sdc
set_option -top_module wt_v9968_mirror
set_option -output_base_name wt_v9968_mirror
set_option -verilog_std v2001
set_option -vhdl_std vhd1993
set_option -use_sspi_as_gpio 1
set_option -loading_rate 250/12
set_option -bit_security 1
set po 1
if {[info exists ::env(PLACE)]} { set po $::env(PLACE) }
set_option -place_option $po
set_option -route_option 1
set_option -route_maxfan 100
set_option -maxfan 1000
run all
