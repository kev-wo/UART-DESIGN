-- Debug-message character ROM (structural).  Message for traffic-light state st = s1 s0,
-- character index idx = 0..5:
--     idx :  0    1    2    3    4    5
--     A 00:  M    g    _    S    r    CR      "Mg_Sr"
--     C 01:  M    y    _    S    r    CR      "My_Sr"
--     D 11:  M    r    _    S    g    CR      "Mr_Sg"
--     E 10:  M    r    _    S    y    CR      "Mr_Sy"
-- Each output bit is an 8-to-1 multiplexer addressed by idx; its data inputs are constants
-- (M = 0x4D, '_' = 0x5F, S = 0x53, CR = 0x0D) or the bits of the two state-dependent letters
--   LM (main-street letter: g, y, r, r)   LS (side-street letter: r, r, g, y)
-- g = 0x67 = 0110_0111   y = 0x79 = 0111_1001   r = 0x72 = 0111_0010
-- From 2-variable K-maps:
--   LM4 = s1 + s0     LM3 = s1'.s0    LM2 = s1'.s0'   LM1 = s1 + s0'   LM0 = s1'
--   LS4 = s1' + s0'   LS3 = s1.s0'    LS2 = s1.s0     LS1 = s1' + s0   LS0 = s1
--   LM7 = LS7 = 0     LM6 = LS6 = 1   LM5 = LS5 = 1
-- Inversion (debug option toggled by a received character): letters change case, i.e. bit 5
-- is complemented when invert = 1 and idx is a letter position (0, 1, 3, 4):
--   letter = i1'.i0' + i2'.i0         ch5 = mux5 xor (invert.letter)
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity char_rom is
  port (
    st  : in  std_logic_vector(1 downto 0);          -- state reported (s1 s0)
    idx : in  std_logic_vector(2 downto 0);          -- character index 0..5
    invert : in std_logic;                           -- invert (swap case of) the letters
    ch  : out std_logic_vector(7 downto 0)           -- ASCII code
  );
end char_rom;

architecture struct of char_rom is
  constant C_M  : std_logic_vector(7 downto 0) := x"4D";
  constant C_US : std_logic_vector(7 downto 0) := x"5F";
  constant C_S  : std_logic_vector(7 downto 0) := x"53";
  constant C_CR : std_logic_vector(7 downto 0) := x"0D";
  signal s1, s0, ns1, ns0 : std_logic;
  signal lm, ls  : std_logic_vector(7 downto 0);
  signal mx      : std_logic_vector(6 downto 0);
  signal ni2, ni1, ni0, la, lb, letter, flip : std_logic;
begin
  s1 <= st(1);  s0 <= st(0);
  u_ns1 : inv port map (a => s1, y => ns1);
  u_ns0 : inv port map (a => s0, y => ns0);

  -- main-street letter LM
  lm(7) <= '0';  lm(6) <= '1';  lm(5) <= '1';
  u_lm4 : or2  port map (a => s1,  b => s0,  y => lm(4));
  u_lm3 : and2 port map (a => ns1, b => s0,  y => lm(3));
  u_lm2 : and2 port map (a => ns1, b => ns0, y => lm(2));
  u_lm1 : or2  port map (a => s1,  b => ns0, y => lm(1));
  lm(0) <= ns1;
  -- side-street letter LS
  ls(7) <= '0';  ls(6) <= '1';  ls(5) <= '1';
  u_ls4 : or2  port map (a => ns1, b => ns0, y => ls(4));
  u_ls3 : and2 port map (a => s1,  b => ns0, y => ls(3));
  u_ls2 : and2 port map (a => s1,  b => s0,  y => ls(2));
  u_ls1 : or2  port map (a => ns1, b => s0,  y => ls(1));
  ls(0) <= s1;

  -- one 8-to-1 multiplexer per bit (bit 7 is 0 for every character)
  g_bit : for i in 0 to 6 generate
    signal dv : std_logic_vector(7 downto 0);
  begin
    dv <= '0' & '0' & C_CR(i) & ls(i) & C_S(i) & C_US(i) & lm(i) & C_M(i);   -- idx 7..0
    m  : mux8_1 port map (d => dv, s => idx, y => mx(i));
  end generate;

  -- case inversion of the letters
  u_ni2 : inv  port map (a => idx(2), y => ni2);
  u_ni1 : inv  port map (a => idx(1), y => ni1);
  u_ni0 : inv  port map (a => idx(0), y => ni0);
  u_la  : and2 port map (a => ni1, b => ni0,    y => la);
  u_lb  : and2 port map (a => ni2, b => idx(0), y => lb);
  u_let : or2  port map (a => la, b => lb, y => letter);
  u_flp : and2 port map (a => invert, b => letter, y => flip);
  u_x5  : xor2 port map (a => mx(5), b => flip, y => ch(5));

  ch(7) <= '0';
  ch(6) <= mx(6);
  ch(4 downto 0) <= mx(4 downto 0);
end struct;
