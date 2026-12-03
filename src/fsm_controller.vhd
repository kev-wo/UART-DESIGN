-- Moore FSM controller for the traffic light (reduced 4-state machine, Gray assignment),
-- built from gates and D flip-flops only.
--   A = 00 : MS green,  SS red     C = 01 : MS yellow, SS red
--   D = 11 : MS red,    SS green   E = 10 : MS red,    SS yellow
-- State bits are y1 y0.  Design equations (from the K-maps, D flip-flops):
--   Y1 = y1.t' + y0.t
--   Y0 = y1'.y0 + y0.c' + y1'.c.x
-- Lights are one-hot (R,Y,G) = [2..0] and depend only on the state (Moore):
--   MSTL = ( y1 , y1'.y0 , y1'.y0' )      SSTL = ( y1' , y1.y0' , y1.y0 )
-- The block also decodes the datapath control signals from the state.
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity fsm_controller is
  port (
    clk, reset : in  std_logic;
    en          : in  std_logic;                      -- slow enable (1 Hz tick AND LOAD_FSM)
    x           : in  std_logic;                      -- debounced car sensor
    c           : in  std_logic;                      -- selected green counter expired
    t           : in  std_logic;                      -- yellow timer expired
    state       : out std_logic_vector(1 downto 0);   -- y1 y0
    mstl        : out std_logic_vector(2 downto 0);   -- R Y G
    sstl        : out std_logic_vector(2 downto 0);
    sel_ss      : out std_logic;                      -- 0 = main street selected, 1 = side street
    ms_clr, ms_inc : out std_logic;                   -- main-street green counter control
    ss_clr, ss_inc : out std_logic;                   -- side-street green counter control
    tm_clr, tm_inc : out std_logic                    -- yellow timer control
  );
end fsm_controller;

architecture struct of fsm_controller is
  signal y1, y0, ny1, ny0, nc, nt : std_logic;
  signal d1, d0                   : std_logic;
  signal p1a, p1b                 : std_logic;            -- Y1 product terms
  signal p0a, p0b, p0c            : std_logic;            -- Y0 product terms
  signal is_a, is_d, is_yel       : std_logic;
  signal ms_y, ss_y               : std_logic;            -- yellow lamps
  signal i_ms_clr, i_ms_inc, i_ss_clr, i_ss_inc, i_tm_clr, i_tm_inc : std_logic;
begin
  -- inverters
  u_ny1 : inv port map (a => y1, y => ny1);
  u_ny0 : inv port map (a => y0, y => ny0);
  u_nc  : inv port map (a => c,  y => nc);
  u_nt  : inv port map (a => t,  y => nt);

  -- next-state logic: Y1 = y1.t' + y0.t
  u_p1a : and2 port map (a => y1, b => nt, y => p1a);
  u_p1b : and2 port map (a => y0, b => t,  y => p1b);
  u_d1  : or2  port map (a => p1a, b => p1b, y => d1);

  -- next-state logic: Y0 = y1'.y0 + y0.c' + y1'.c.x
  u_p0a : and2 port map (a => ny1, b => y0, y => p0a);
  u_p0b : and2 port map (a => y0,  b => nc, y => p0b);
  u_p0c : and3 port map (a => ny1, b => c, c => x, y => p0c);
  u_d0  : or3  port map (a => p0a, b => p0b, c => p0c, y => d0);

  -- state register
  ff1 : dff_en port map (clk => clk, reset => reset, en => en, d => d1, q => y1);
  ff0 : dff_en port map (clk => clk, reset => reset, en => en, d => d0, q => y0);

  state <= y1 & y0;

  -- state decodes (shared by lights and datapath controls)
  u_isa : and2 port map (a => ny1, b => ny0, y => is_a);      -- state A
  u_isd : and2 port map (a => y1,  b => y0,  y => is_d);      -- state D
  u_yel : xor2 port map (a => y1,  b => y0,  y => is_yel);    -- states C and E
  u_msy : and2 port map (a => ny1, b => y0,  y => ms_y);      -- state C
  u_ssy : and2 port map (a => y1,  b => ny0, y => ss_y);      -- state E

  -- Moore outputs, (R, Y, G)
  mstl <= y1 & ms_y & is_a;
  sstl <= ny1 & ss_y & is_d;

  -- datapath controls
  sel_ss <= y1;                                                -- A,C -> main ; D,E -> side
  u_msclr : inv  port map (a => is_a, y => i_ms_clr);
  u_msinc : and2 port map (a => is_a, b => nc, y => i_ms_inc);
  u_ssclr : inv  port map (a => is_d, y => i_ss_clr);
  u_ssinc : and2 port map (a => is_d, b => nc, y => i_ss_inc);
  u_tmclr : inv  port map (a => is_yel, y => i_tm_clr);
  u_tminc : and2 port map (a => is_yel, b => nt, y => i_tm_inc);
  ms_clr <= i_ms_clr;  ms_inc <= i_ms_inc;
  ss_clr <= i_ss_clr;  ss_inc <= i_ss_inc;
  tm_clr <= i_tm_clr;  tm_inc <= i_tm_inc;
end struct;
