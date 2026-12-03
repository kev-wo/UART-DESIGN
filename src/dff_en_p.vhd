-- D flip-flop with asynchronous active-high PRESET (resets to '1') and synchronous enable.
-- Atomic module, used where a register must power up as '1' (TxD idle line, TDRE "empty"
-- flag, transmit shift register, "print the first message" request).
library ieee;
use ieee.std_logic_1164.all;

entity dff_en_p is
  port (
    clk   : in  std_logic;
    reset : in  std_logic;   -- asynchronous, active high: forces q = '1'
    en    : in  std_logic;   -- clock enable
    d     : in  std_logic;
    q     : out std_logic
  );
end dff_en_p;

architecture rtl of dff_en_p is
begin
  process (clk, reset)
  begin
    if reset = '1' then
      q <= '1';
    elsif rising_edge(clk) then
      if en = '1' then
        q <= d;
      end if;
    end if;
  end process;
end rtl;
