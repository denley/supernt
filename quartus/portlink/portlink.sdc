# Timing constraints for quartus/portlink.
create_clock -name clk -period 13.468 [get_ports clk]
derive_clock_uncertainty
set_clock_uncertainty -add -hold -enable_same_physical_edge -from [get_clocks clk] -to [get_clocks clk] 0.05

# Video out to the AD9889B, as quartus/hwtest.
create_generated_clock -name pclk_out -source [get_ports clk] -invert [get_ports pclk]
set video_out [get_ports {ch1[*] ch2[*] ch3[*] s0 s1 s2}]
set_output_delay -clock pclk_out -max 1.5 $video_out
set_output_delay -clock pclk_out -min -1.0 $video_out
# Microsecond controller waveforms, asynchronous inputs.
set_false_path -from [get_ports {pad_t12 pad_d6 bridge_h10}]
set_false_path -to [get_ports {pad_p14 pad_j13 pad_k16}]
