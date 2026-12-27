# Run this script from Vivado 2024.2 or 2022.2: Tools -> Run Tcl Script...
# It creates a fresh Vivado project for Digilent Arty A7-35T.
set script_dir [file dirname [file normalize [info script]]]
set project_dir [file join $script_dir "vivado_project"]

# Do not overwrite an existing project (open its .xpr instead).
if {[file exists [file join $project_dir "uart_bram_bootloader.xpr"]]} {
    error "Project already exists. Open vivado_project/uart_bram_bootloader.xpr or rename the output folder before recreating."
}
create_project uart_bram_bootloader $project_dir -part xc7a35ticsg324-1L
set_property target_language VHDL [current_project]
set_property simulator_language VHDL [current_project]

add_files [glob -nocomplain [file join $script_dir "src" "*.vhd"]]
set_property top top [get_filesets sources_1]

add_files -fileset constrs_1 [file join $script_dir "constraints" "arty_a7_35_uart_bram.xdc"]
add_files -fileset sim_1 [file join $script_dir "sim" "tb_top.vhd"]
set_property top tb_top [get_filesets sim_1]
set_property xsim.simulate.runtime 20ms [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Project created: $project_dir/uart_bram_bootloader.xpr"
puts "Design top: top | Simulation top: tb_top"
