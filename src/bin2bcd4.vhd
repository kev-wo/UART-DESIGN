-- 4-bit binary (0..15) to two-digit BCD converter, gate-level structural.
--   tens digit (0 or 1) = t,  ones digit = o3 o2 o1 o0
--   t  = b3.(b2 + b1)
--   o0 = b0
--   o1 = b3'.b1 + b3.b2.b1'
--   o2 = b2.(b3' + b1)
--   o3 = b3.b2'.b1'
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity bin2bcd4 is
  port (
    b    : in  std_logic_vector(3 downto 0);
    tens : out std_logic;
    ones : out std_logic_vector(3 downto 0)
  );
end bin2bcd4;

architecture struct of bin2bcd4 is
  signal nb3, nb2, nb1 : std_logic;
  signal u, p1, p2, w  : std_logic;
begin
  u_nb3 : inv port map (a => b(3), y => nb3);
  u_nb2 : inv port map (a => b(2), y => nb2);
  u_nb1 : inv port map (a => b(1), y => nb1);

  u_u    : or2  port map (a => b(2), b => b(1), y => u);
  u_tens : and2 port map (a => b(3), b => u, y => tens);

  ones(0) <= b(0);                                              -- wiring

  u_p1 : and2 port map (a => nb3,  b => b(1), y => p1);
  u_p2 : and3 port map (a => b(3), b => b(2), c => nb1, y => p2);
  u_o1 : or2  port map (a => p1,   b => p2,   y => ones(1));

  u_w  : or2  port map (a => nb3, b => b(1), y => w);
  u_o2 : and2 port map (a => b(2), b => w,   y => ones(2));

  u_o3 : and3 port map (a => b(3), b => nb2, c => nb1, y => ones(3));
end struct;
