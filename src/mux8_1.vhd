-- 1-bit 8-to-1 multiplexer (structural): a tree of seven 2-to-1 multiplexers.
--   y = d(s)   with s = s2 s1 s0
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity mux8_1 is
  port (
    d : in  std_logic_vector(7 downto 0);
    s : in  std_logic_vector(2 downto 0);
    y : out std_logic
  );
end mux8_1;

architecture struct of mux8_1 is
  signal l1 : std_logic_vector(3 downto 0);
  signal l2 : std_logic_vector(1 downto 0);
begin
  g1 : for i in 0 to 3 generate
    m : mux2_1 port map (a => d(2*i), b => d(2*i+1), s => s(0), y => l1(i));
  end generate;
  m20 : mux2_1 port map (a => l1(0), b => l1(1), s => s(1), y => l2(0));
  m21 : mux2_1 port map (a => l1(2), b => l1(3), s => s(1), y => l2(1));
  m3  : mux2_1 port map (a => l2(0), b => l2(1), s => s(2), y => y);
end struct;
