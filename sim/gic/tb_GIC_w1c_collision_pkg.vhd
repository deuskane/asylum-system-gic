-------------------------------------------------------------------------------
-- Title      : tb_GIC_w1c_collision_pkg
-- Project    : Asylum
-------------------------------------------------------------------------------
-- File       : tb_GIC_w1c_collision_pkg.vhd
-- Author     : Mathieu Rosiere
-- Company    :
-- Created    : 2026-12-04
-- Platform   :
-- Standard   : VHDL'08
-------------------------------------------------------------------------------
-- Description:
--  Scenario w1c_collision of tb_GIC : a one cycle event on line 0 and the
--  software write of 1 to ISR bit 0, the event swept from 0 to C_DELAY_MAX
--  cycles after the request, the write C_WRITE_DELAY cycles after it. The
--  event reaches the ISR at the edge where the line is active (2 edges later
--  through the synchronizer). An event before the write is cleared by it ;
--  an event in the cycle of the write, or after it, stays in the ISR (rw1c
--  with priority "hw"). Each of the three orders is reached at least once.
-------------------------------------------------------------------------------
-- Copyright (c) 2026
-------------------------------------------------------------------------------
-- Revisions  :
-- Date        Version  Author   Description
-- 2026-12-04  1.0      mrosiere Created
-------------------------------------------------------------------------------

library ieee;
use     ieee.std_logic_1164.all;

library uvvm_util;
context uvvm_util.uvvm_util_context;

library bitvis_vip_sbi;
use     bitvis_vip_sbi.sbi_bfm_pkg.all;

library asylum;
use     asylum.GIC_csr_pkg.all;

library work;
use     work.tb_GIC_bfm_pkg.all;

package tb_GIC_w1c_collision_pkg is

  -- Event on line 0 swept around the software clear of its ISR bit
  procedure run
    (constant its_sync : in    std_logic_vector -- ITS_SYNC_ENABLE, line i = its_sync(i)
    ;signal   clk      : in    std_logic
    ;signal   sbi_if   : inout t_sbi_if
    ;signal   its      : out   std_logic_vector
    ;signal   mon      : in    t_tb_mon
    );

end package tb_GIC_w1c_collision_pkg;

package body tb_GIC_w1c_collision_pkg is

  -- Event from 0 to C_DELAY_MAX cycles after the request, write of the ISR
  -- C_WRITE_DELAY cycles after it : events before, in the cycle of and after
  -- the write, with and without the synchronizer
  constant C_DELAY_MAX   : natural := 10;
  constant C_WRITE_DELAY : natural := 3;

  procedure run
    (constant its_sync : in    std_logic_vector
    ;signal   clk      : in    std_logic
    ;signal   sbi_if   : inout t_sbi_if
    ;signal   its      : out   std_logic_vector
    ;signal   mon      : in    t_tb_mon
    ) is
    alias    its_sync_n : std_logic_vector(its_sync'length-1 downto 0) is its_sync;
    constant C_LINE0    : std_logic_vector(its'length-1 downto 0) := (0 => '1', others => '0');
    constant C_NONE     : std_logic_vector(its'length-1 downto 0) := (others => '0');
    variable v_latency  : natural;                        -- Edges between the active line and the ISR update
    variable v_order    : integer;                        -- Event edge - write edge
    variable v_before   : natural := 0;
    variable v_same     : natural := 0;
    variable v_after    : natural := 0;
  begin
    log(ID_SEQUENCER, "w1c_collision : event on line 0 around the write of 1 to ISR bit 0", C_TB_SCOPE);
    v_latency := 2 when its_sync_n(0) = '1' else 0;

    for delay in 0 to C_DELAY_MAX loop
      -- One cycle event, delay cycles after this falling edge ; the write
      -- C_WRITE_DELAY cycles after it
      wait until falling_edge(clk);
      its <= C_LINE0 after delay*C_CLK_PERIOD, C_NONE after (delay+1)*C_CLK_PERIOD;
      cycles(C_WRITE_DELAY, clk);
      wr(GIC_ISR, one_hot(0), "Clear ISR bit 0, event " & to_string(delay) & " cycles after the request", clk, sbi_if);
      cycles(C_DELAY_MAX + 4, clk);                       -- The event reached the ISR

      v_order := mon.pulse_cyc + v_latency - mon.write_cyc;
      if    v_order < 0
      then
        v_before := v_before + 1;
        chk(GIC_ISR, x"00"      , "Event before the clear : cleared"          , clk, sbi_if);
      elsif v_order = 0
      then
        v_same   := v_same   + 1;
        chk(GIC_ISR, one_hot(0) , "Event in the cycle of the clear : kept"    , clk, sbi_if);
      else
        v_after  := v_after  + 1;
        chk(GIC_ISR, one_hot(0) , "Event after the clear : latched"           , clk, sbi_if);
      end if;
      wr(GIC_ISR, x"FF", "Clear the ISR", clk, sbi_if);
    end loop;

    check_value(v_before > 0, TB_ERROR, "An event before the clear"         , C_TB_SCOPE);
    check_value(v_same   > 0, TB_ERROR, "An event in the cycle of the clear", C_TB_SCOPE);
    check_value(v_after  > 0, TB_ERROR, "An event after the clear"          , C_TB_SCOPE);
  end procedure;

end package body tb_GIC_w1c_collision_pkg;
