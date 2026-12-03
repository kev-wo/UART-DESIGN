-- 4-bit "greater than or equal" comparator (ge = '1' when a >= b), gate level:
--   ge = g3 + e3.(g2 + e2.(g1 + e1.(g0 + e0)))
-- Used for "green counter has reached its limit": a >= comparison (instead of =) means the
-- state still expires correctly if the limit switches are lowered below the running count.
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity comp_ge4 is
  port (
    a, b : in  std_logic_vector(3 downto 0);
    ge   : out std_logic
  );
end comp_ge4;

architecture struct of comp_ge4 is
  signal e, g : std_logic_vector(3 downto 0);
  signal o0, a1, o1, a2, o2, a3 : std_logic;
begin
  cells : for i in 0 to 3 generate
    c : comp1 port map (a => a(i), b => b(i), eq => e(i), gt => g(i));
  end generate;

  u_o0 : or2  port map (a => g(0), b => e(0), y => o0);
  u_a1 : and2 port map (a => e(1), b => o0,   y => a1);
  u_o1 : or2  port map (a => g(1), b => a1,   y => o1);
  u_a2 : and2 port map (a => e(2), b => o1,   y => a2);
  u_o2 : or2  port map (a => g(2), b => a2,   y => o2);
  u_a3 : and2 port map (a => e(3), b => o2,   y => a3);
  u_ge : or2  port map (a => g(3), b => a3,   y => ge);
end struct;
