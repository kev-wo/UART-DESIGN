-- BCD digit (0-9) to 7-segment decoder, gate-level structural (generated from the K-map
-- equations in gen_seg7.py; inputs 10-15 are don't-cares).  Outputs are ACTIVE LOW, ordered
-- y(0)=CA(a) ... y(6)=CG(g), as on the Nexys A7 cathode bus.
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity seg7_dec is
  port (
    d : in  std_logic_vector(3 downto 0);
    y : out std_logic_vector(6 downto 0)
  );
end seg7_dec;

architecture struct of seg7_dec is
  signal d3, d2, d1, d0, nd3, nd2, nd1, nd0 : std_logic;
  signal o14 : std_logic;
  signal o9 : std_logic;
  signal t1 : std_logic;
  signal t10 : std_logic;
  signal t11 : std_logic;
  signal t12 : std_logic;
  signal t13 : std_logic;
  signal t15 : std_logic;
  signal t16 : std_logic;
  signal t2 : std_logic;
  signal t3 : std_logic;
  signal t4 : std_logic;
  signal t5 : std_logic;
  signal t6 : std_logic;
  signal t7 : std_logic;
  signal t8 : std_logic;
begin
  d3 <= d(3);  d2 <= d(2);  d1 <= d(1);  d0 <= d(0);   -- wiring
  u_nd3 : inv port map (a => d3, y => nd3);
  u_nd2 : inv port map (a => d2, y => nd2);
  u_nd1 : inv port map (a => d1, y => nd1);
  u_nd0 : inv port map (a => d0, y => nd0);
  u4 : and3 port map (a => d2, b => nd0, c => nd1, y => t1);
  u5 : and4 port map (a => d0, b => nd1, c => nd2, d => nd3, y => t2);
  u6 : or2 port map (a => t1, b => t2, y => y(0));
  u7 : and3 port map (a => d0, b => d2, c => nd1, y => t3);
  u8 : and3 port map (a => d1, b => d2, c => nd0, y => t4);
  u9 : or2 port map (a => t3, b => t4, y => y(1));
  u10 : and3 port map (a => d1, b => nd0, c => nd2, y => t5);
  -- segment 2 is a single product term
  u12 : or2 port map (a => t5, b => t5, y => y(2));
  u13 : and3 port map (a => d0, b => d1, c => d2, y => t6);
  u14 : and3 port map (a => d2, b => nd0, c => nd1, y => t7);
  u15 : and4 port map (a => d0, b => nd1, c => nd2, d => nd3, y => t8);
  u16 : or2 port map (a => t6, b => t7, y => o9);
  u17 : or2 port map (a => o9, b => t8, y => y(3));
  u18 : and2 port map (a => d2, b => nd1, y => t10);
  u19 : or2 port map (a => d0, b => t10, y => y(4));
  u20 : and2 port map (a => d0, b => d1, y => t11);
  u21 : and2 port map (a => d1, b => nd2, y => t12);
  u22 : and3 port map (a => d0, b => nd2, c => nd3, y => t13);
  u23 : or2 port map (a => t11, b => t12, y => o14);
  u24 : or2 port map (a => o14, b => t13, y => y(5));
  u25 : and3 port map (a => d0, b => d1, c => d2, y => t15);
  u26 : and3 port map (a => nd1, b => nd2, c => nd3, y => t16);
  u27 : or2 port map (a => t15, b => t16, y => y(6));
end struct;
