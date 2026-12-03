-- Traffic light controller from Lab 3, modified for this project (structural).
-- Same 4-state Moore FSM (fsm_controller, Gray coded):
--   A = 00 : Mg_Sr     C = 01 : My_Sr     D = 11 : Mr_Sg     E = 10 : Mr_Sy
-- Changes with respect to Lab 3:
--   * the clock divider is outside (shared with the rest of the system), the FSM advances on
--     the 1 Hz enable tick_1hz (LOAD_FSM removed)
--   * the 2-bit state is exported as the "state information" for the UART FSM
--   * switch inputs follow table 4/5 of the project: SW1 = green time (both streets),
--     SW2 = yellow time (both streets); both compared with ">=" so lowering a switch while
--     the counter is running still ends the state
--   * count = value of the counter that is currently running (green counter in A / D,
--     yellow timer in C / E) for the seven-segment display
-- Timing convention (unchanged): a limit N lasts N + 1 seconds; the main-street green is
-- held after its limit until a car is detected on the side street.
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity traffic_light is
  port (
    clk, reset : in  std_logic;
    tick_1hz   : in  std_logic;                      -- 1 Hz enable strobe
    tick_100hz : in  std_logic;                      -- debouncer sample strobe
    sscs       : in  std_logic;                      -- side street car sensor (asynchronous)
    sw_green   : in  std_logic_vector(3 downto 0);   -- SW1: green time
    sw_yellow  : in  std_logic_vector(3 downto 0);   -- SW2: yellow time
    state      : out std_logic_vector(1 downto 0);   -- state information y1 y0
    mstl, sstl : out std_logic_vector(2 downto 0);   -- (R, Y, G)
    count      : out std_logic_vector(3 downto 0)    -- running counter value
  );
end traffic_light;

architecture struct of traffic_light is
  signal x, c, t : std_logic;
  signal sel_ss, ms_clr, ms_inc, ss_clr, ss_inc, tm_clr, tm_inc : std_logic;
  signal ms_cnt, ss_cnt, tm_cnt, cnt_sel : std_logic_vector(3 downto 0);
begin
  u_deb : debouncer port map (clk => clk, reset => reset, tick_100hz => tick_100hz, din => sscs, dout => x);

  u_fsm : fsm_controller
    port map (clk => clk, reset => reset, en => tick_1hz, x => x, c => c, t => t,
              state => state, mstl => mstl, sstl => sstl,
              sel_ss => sel_ss, ms_clr => ms_clr, ms_inc => ms_inc,
              ss_clr => ss_clr, ss_inc => ss_inc, tm_clr => tm_clr, tm_inc => tm_inc);

  -- green counters (main street in A, side street in D) and their comparator
  u_msc : counter4 port map (clk => clk, reset => reset, en => tick_1hz, clr => ms_clr, inc => ms_inc, q => ms_cnt);
  u_ssc : counter4 port map (clk => clk, reset => reset, en => tick_1hz, clr => ss_clr, inc => ss_inc, q => ss_cnt);
  u_mux_cnt : mux2_4   port map (a => ms_cnt, b => ss_cnt, s => sel_ss, y => cnt_sel);
  u_cmp_c   : comp_ge4 port map (a => cnt_sel, b => sw_green, ge => c);

  -- yellow timer (shared by C and E)
  u_tmr   : counter4 port map (clk => clk, reset => reset, en => tick_1hz, clr => tm_clr, inc => tm_inc, q => tm_cnt);
  u_cmp_t : comp_ge4 port map (a => tm_cnt, b => sw_yellow, ge => t);

  -- displayed value: tm_clr = 1 exactly in the green states A and D
  u_mux_disp : mux2_4 port map (a => tm_cnt, b => cnt_sel, s => tm_clr, y => count);
end struct;
