-- Debuggable traffic light controller (structural), figure 7 / table 4 interface.
-- Blocks (figure 9): clock divider, traffic light controller (Lab 3), UART FSM (simulated
-- microcontroller), UART, seven-segment display of the counter (bonus).
-- GReset is the board's active-low CPU_RESETN; it is inverted ONCE here to form the single
-- active-high reset distributed to every block.
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity debuggable_tlc is
  generic (
    DIV_1HZ     : positive := 100000000;   -- GClock cycles per second
    DIV_100HZ   : positive := 1000000;     -- GClock cycles per 10 ms (debouncer)
    REFRESH_BIT : natural  := 16           -- display refresh counter bit (~763 Hz)
  );
  port (
    GClock     : in  std_logic;                      -- 100 MHz
    GReset     : in  std_logic;                      -- active low
    SSCS       : in  std_logic;                      -- side street car sensor
    SW1, SW2   : in  std_logic_vector(3 downto 0);   -- green time, yellow time
    RxD        : in  std_logic;
    TxD        : out std_logic;
    MSTL, SSTL : out std_logic_vector(2 downto 0);   -- (R, Y, G)
    BCD1, BCD2 : out std_logic_vector(3 downto 0);   -- counter, ones / tens
    SEG        : out std_logic_vector(6 downto 0);   -- CA..CG
    AN         : out std_logic_vector(7 downto 0)
  );
end debuggable_tlc;

architecture struct of debuggable_tlc is
  signal reset, tick_1hz, tick_100hz : std_logic;
  signal state      : std_logic_vector(1 downto 0);
  signal count      : std_logic_vector(3 downto 0);
  signal sel, rw, irq, inv_flag : std_logic;
  signal addr       : std_logic_vector(1 downto 0);
  signal bus_c2u, bus_u2c : std_logic_vector(7 downto 0);
begin
  u_rst : inv port map (a => GReset, y => reset);

  u_div : clk_div generic map (DIV_1HZ => DIV_1HZ, DIV_100HZ => DIV_100HZ, DIV_SCAN => DIV_100HZ)
                  port map (clk => GClock, reset => reset, tick_1hz => tick_1hz,
                            tick_100hz => tick_100hz, tick_scan => open);

  u_tl : traffic_light
    port map (clk => GClock, reset => reset, tick_1hz => tick_1hz, tick_100hz => tick_100hz,
              sscs => SSCS, sw_green => SW1, sw_yellow => SW2,
              state => state, mstl => MSTL, sstl => SSTL, count => count);

  u_cpu : uart_fsm
    port map (clk => GClock, reset => reset, tl_state => state, irq => irq,
              data_in => bus_u2c, sel => sel, rw => rw, addr => addr,
              data_out => bus_c2u, invert => inv_flag);

  u_uart : uart
    port map (clk => GClock, reset => reset, sel => sel, rw => rw, addr => addr,
              din => bus_c2u, dout => bus_u2c, irq => irq, rxd => RxD, txd => TxD);

  u_disp : seg_display generic map (REFRESH_BIT => REFRESH_BIT)
    port map (clk => GClock, reset => reset, value => count,
              bcd1 => BCD1, bcd2 => BCD2, seg => SEG, an => AN);
end struct;
