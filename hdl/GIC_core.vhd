-------------------------------------------------------------------------------
-- Title      : GIC_core
-- Project    : PicoSOC
-------------------------------------------------------------------------------
-- File       : GIC_core.vhd
-- Author     : Mathieu Rosiere
-- Company    : 
-- Created    : 2025-07-04
-- Last update: 2025-07-31
-- Platform   : 
-- Standard   : VHDL'87
-------------------------------------------------------------------------------
-- Description:
--  Combinational part of an interrupt bank : the events to set in the
--  status register (isr_set_o, for a csr_reg rw1c with priority "hw" : an
--  event in the cycle of a software clear is kept) and the merged
--  interrupt itm_o = OR(isr and imr).
-------------------------------------------------------------------------------
-- Copyright (c) 2017
-------------------------------------------------------------------------------
-- Revisions  :
-- Date        Version  Author  Description
-- 2025-07-04  0.1      mrosiere Created
-- 2026-12-04  1.0      mrosiere isr_o (its or isr_i) replaced by isr_set_o
--                               (its) : the status register is a rw1c with
--                               priority "hw" (regtool >= 2.12.0)
-------------------------------------------------------------------------------

library IEEE;
use     IEEE.STD_LOGIC_1164.ALL;
use     IEEE.numeric_std.ALL;
use     ieee.std_logic_textio.all;
use     std.textio.all;

library asylum;
use     asylum.logic_pkg.all;
use     asylum.pbi_pkg.all;
use     asylum.GIC_pkg.all;
use     asylum.GIC_csr_pkg.all;

entity GIC_core is
  port   (
    -- Interrupt Interface
    itm_o            : out std_logic;        -- Interruption  Output (Merged) 
    its_i            : in  std_logic_vector; -- Interruptions Input

    -- IT Bank
    isr_i            : in  std_logic_vector; -- Interruption Statut register (Current)
    isr_set_o        : out std_logic_vector; -- Interruption Statut register : bits to set (events)
    imr_i            : in  std_logic_vector  -- Interruption Mask   register (Current)
    );

end entity GIC_core;

architecture rtl of GIC_core is

  -- The lines are mapped by position, whatever the bounds and the direction
  -- of its_i : the rightmost element of its_i is line 0 = ISR bit 0
  alias    its_n : std_logic_vector(its_i'length-1 downto 0) is its_i;

  signal   its : std_logic_vector(isr_i'range);
  
begin  -- architecture rtl

  -----------------------------------------------------------------------------
  -- Parameters checks
  -----------------------------------------------------------------------------
  assert its_i'length <= isr_i'length
    report "GIC_core : its_i has "&integer'image(its_i'length)&" lines, the ISR has only "&integer'image(isr_i'length)&" bits"
    severity failure;

  its       <= std_logic_vector(resize(unsigned(its_n), its'length));
  -- The ISR latches the raw events (masked lines included : polling possible,
  -- no event lost while masked), the IMR only masks the merged output. The
  -- ISR keeps its bits (rw1c, priority "hw") : only the events are given
  isr_set_o <= its;
  itm_o <= reduce_or(isr_i and imr_i);

end architecture rtl;
