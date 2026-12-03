-- Top level for the Nexys A7-100T: board pin names (table 5 / pin_map.xdc) wired to the
-- debuggable traffic light controller. Pure wiring, no logic.
--   LED16 / LED17 RGB: red = R, green = G, blue channel = yellow (as specified)
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity top_level is
  port (
    CLK100MHZ    : in  std_logic;
    CPU_RESETN   : in  std_logic;                     -- active low
    SW           : in  std_logic_vector(7 downto 0);  -- SW[3:0] green time, SW[7:4] yellow time
    BTNC         : in  std_logic;                     -- car sensor (active high)
    UART_TXD_IN  : in  std_logic;                     -- serial data from the PC  (RxD)
    UART_RXD_OUT : out std_logic;                     -- serial data to the PC    (TxD)
    LED16_R, LED16_G, LED16_B : out std_logic;        -- main street light
    LED17_R, LED17_G, LED17_B : out std_logic;        -- side street light
    CA, CB, CC, CD, CE, CF, CG : out std_logic;       -- 7-segment cathodes (active low)
    AN           : out std_logic_vector(7 downto 0)   -- 7-segment anodes (active low)
  );
end top_level;

architecture struct of top_level is
  signal mstl, sstl : std_logic_vector(2 downto 0);
  signal seg        : std_logic_vector(6 downto 0);
  signal bcd1, bcd2 : std_logic_vector(3 downto 0);
begin
  u_core : debuggable_tlc
    generic map (DIV_1HZ => 100000000, DIV_100HZ => 1000000, REFRESH_BIT => 16)
    port map (GClock => CLK100MHZ, GReset => CPU_RESETN, SSCS => BTNC,
              SW1 => SW(3 downto 0), SW2 => SW(7 downto 4),
              RxD => UART_TXD_IN, TxD => UART_RXD_OUT,
              MSTL => mstl, SSTL => sstl, BCD1 => bcd1, BCD2 => bcd2, SEG => seg, AN => AN);

  LED16_R <= mstl(2);  LED16_B <= mstl(1);  LED16_G <= mstl(0);
  LED17_R <= sstl(2);  LED17_B <= sstl(1);  LED17_G <= sstl(0);
  CA <= seg(0);  CB <= seg(1);  CC <= seg(2);  CD <= seg(3);
  CE <= seg(4);  CF <= seg(5);  CG <= seg(6);
end struct;
