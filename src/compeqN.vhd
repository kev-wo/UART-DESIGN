-- N-bit equality comparator (structural): eq = AND over i of (a(i) xnor b(i)),
-- built from 1-bit comparator cells and a ripple chain of 2-input AND gates.
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity compeqN is
  generic (N : positive := 8);
  port (
    a, b : in  std_logic_vector(N-1 downto 0);
    eq   : out std_logic
  );
end compeqN;

architecture struct of compeqN is
  signal e, acc : std_logic_vector(N-1 downto 0);
begin
  g : for i in 0 to N-1 generate
    c : comp1 port map (a => a(i), b => b(i), eq => e(i), gt => open);
  end generate;
  acc(0) <= e(0);
  chain : for i in 1 to N-1 generate
    u_and : and2 port map (a => acc(i-1), b => e(i), y => acc(i));
  end generate;
  eq <= acc(N-1);
end struct;
