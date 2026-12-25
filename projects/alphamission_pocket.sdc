# Alpha Mission for Analogue Pocket - core timing constraints
# Read after platform/pocket/bsp/pocket/sys_constr.sdc.
#
# The core PLL is reconfigurable (game speed), so its clocks are not named as
# sys_constr.sdc expects; they are grouped here. Timed at the native 53.6 MHz, the
# fastest speed; NTSC lowers all of them together.
set pll_path {ic|core_pll|core_pll_inst|altera_pll_i}
foreach n {0 1 2} {
    set c [get_clocks -nowarn "${pll_path}|cyclonev_pll|counter\[$n\].output_counter|divclk"]
    # an empty collection would turn the line below into a silent no-op
    if {[get_collection_size $c] == 0} {
        post_message -type error "alphamission_pocket.sdc: PLL output $n not found under $pll_path"
    }
}

# core, video and video @90 are one synchronous group (8:1); everything else is unrelated
set_clock_groups -asynchronous -group [get_clocks "${pll_path}|*"]

# PSRAM: asynchronous use, several core cycles per access
set_false_path -to   [get_ports {cram0_* cram1_*}]
set_false_path -from [get_ports {cram0_dq[*] cram1_dq[*] cram0_wait cram1_wait}]
