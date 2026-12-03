-- D flip-flop with asynchronous active-high reset and synchronous enable (atomic module)
library ieee;
use ieee.std_logic_1164.all;

entity dff_en is
  port (
    clk    : in  std_logic;
    reset : in  std_logic;   -- asynchronous, active high
    en     : in  std_logic;   -- clock enable
    d      : in  std_logic;
    q      : out std_logic
  );
end dff_en;

architecture rtl of dff_en is
begin
  process (clk, reset)
  begin
    if reset = '1' then
      q <= '0';
    elsif rising_edge(clk) then
      if en = '1' then
        q <= d;
      end if;
    end if;
  end process;
end rtl;
