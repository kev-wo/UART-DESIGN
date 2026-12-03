-- Self-checking system testbench for debuggable_tlc (traffic light + UART FSM + UART + display).
-- One simulated "second" = SEC clock cycles (2 ms), so that one 6-byte debug message at
-- 38400 baud (6 x 10 x 26.08 us = 1.56 ms) fits inside a second.
-- The testbench contains:
--   * a serial terminal model that decodes TxD (38344 baud, 8N1) into text lines
--   * a serial transmitter model that types characters on RxD
--   * a light monitor that records every state change and checks the counter display
-- Expected behaviour: one debug message per state change (plus one after reset), with the
-- message case inverted after each character typed on the terminal (the current message is
-- re-sent immediately).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_system is
end tb_system;

architecture sim of tb_system is
  constant CLK_P : time    := 10 ns;
  constant SEC   : integer := 200000;                  -- clock cycles per simulated second
  constant BITP  : integer := 2608;                    -- 38344 baud bit period in clocks
  constant NMSG  : integer := 11;
  type msg_array is array (1 to NMSG) of string(1 to 5);
  constant EXPECTED : msg_array := (
    "Mg_Sr",                                           -- after reset
    "My_Sr", "Mr_Sg", "Mr_Sy", "Mg_Sr",                -- car 1
    "mG_sR",                                           -- 'x' typed: inverted, re-sent
    "mY_sR", "mR_sG", "mR_sY", "mG_sR",                -- car 2 (inverted)
    "Mg_Sr");                                          -- 'z' typed: back to normal

  signal clk     : std_logic := '0';
  signal greset  : std_logic := '0';                   -- active low
  signal sscs    : std_logic := '0';
  signal sw1     : std_logic_vector(3 downto 0) := "0010";   -- green  = 2 -> 3 s
  signal sw2     : std_logic_vector(3 downto 0) := "0001";   -- yellow = 1 -> 2 s
  signal rxd     : std_logic := '1';
  signal txd     : std_logic;
  signal mstl, sstl : std_logic_vector(2 downto 0);
  signal bcd1, bcd2 : std_logic_vector(3 downto 0);
  signal seg     : std_logic_vector(6 downto 0);
  signal an      : std_logic_vector(7 downto 0);
  signal done    : boolean := false;
  signal nrx     : integer := 0;                       -- messages received
  signal rx_err, mon_err : integer := 0;

  function light(m, s : std_logic_vector(2 downto 0)) return string is
    function c(v : std_logic_vector(2 downto 0)) return character is
    begin
      if v = "001" then return 'g'; elsif v = "010" then return 'y';
      elsif v = "100" then return 'r'; else return '?'; end if;
    end function;
  begin
    return "M" & c(m) & "_S" & c(s);
  end function;
begin
  dut : entity work.debuggable_tlc
    generic map (DIV_1HZ => SEC, DIV_100HZ => 1000, REFRESH_BIT => 3)
    port map (GClock => clk, GReset => greset, SSCS => sscs, SW1 => sw1, SW2 => sw2,
              RxD => rxd, TxD => txd, MSTL => mstl, SSTL => sstl,
              BCD1 => bcd1, BCD2 => bcd2, SEG => seg, AN => an);

  clk_gen : process
  begin
    while not done loop
      clk <= '0'; wait for CLK_P / 2; clk <= '1'; wait for CLK_P / 2;
    end loop;
    wait;
  end process;

  -- serial terminal model: decodes TxD into lines terminated by CR
  terminal : process
    variable line_buf : string(1 to 16);
    variable n        : integer := 0;
    variable b        : std_logic_vector(7 downto 0);
    variable k        : integer := 0;
    variable errs     : integer := 0;
  begin
    wait until greset = '1';
    loop
      wait until txd = '0';
      wait for (BITP / 2) * CLK_P;                     -- middle of the start bit
      assert txd = '0' report "terminal: start bit glitch" severity error;
      for i in 0 to 7 loop
        wait for BITP * CLK_P;
        b(i) := txd;
      end loop;
      wait for BITP * CLK_P;
      if txd /= '1' then
        errs := errs + 1;
        report "terminal: framing error (stop bit = 0)" severity error;
      end if;
      if b = x"0D" then                                -- carriage return: end of message
        k := k + 1;
        if n = 5 and k <= NMSG and line_buf(1 to 5) = EXPECTED(k) then
          report "terminal line " & integer'image(k) & ": """ & line_buf(1 to 5) & """  (ok)";
        elsif k <= NMSG then
          errs := errs + 1;
          report "terminal line " & integer'image(k) & ": """ & line_buf(1 to n) &
                 """ expected """ & EXPECTED(k) & """" severity error;
        else
          errs := errs + 1;
          report "terminal: unexpected extra line """ & line_buf(1 to n) & """" severity error;
        end if;
        n := 0;
        nrx <= k;
        rx_err <= errs;
      else
        n := n + 1;
        if n <= line_buf'length then
          line_buf(n) := character'val(to_integer(unsigned(b)));
        end if;
      end if;
      -- if it came in at the right moment, the message must match the light state shown
    end loop;
  end process;

  -- light monitor: records state changes and checks the counter on the display
  -- (count = seconds spent in the state, saturated at the switch limit)
  monitor : process
    variable entry   : time := 0 ns;
    variable cur     : string(1 to 5);
    variable k, lim, expv, got : integer;
    variable errs    : integer := 0;
  begin
    wait until greset = '1';
    wait until rising_edge(clk);
    cur := light(mstl, sstl);
    entry := now;
    loop
      wait until mstl'event or sstl'event or done for (SEC / 2) * CLK_P;
      exit when done;
      wait for 1 ns;                                   -- let all lamp bits settle (same edge)
      if light(mstl, sstl) /= cur then
        cur := light(mstl, sstl);
        entry := now;
        report "lights -> " & cur;
        wait for (SEC / 2) * CLK_P - 1 ns;             -- first check in mid-second
      end if;
      -- mid-second check of the displayed counter
      k := (now - entry) / (SEC * CLK_P);
      if cur(2) = 'y' or cur(5) = 'y' then
        lim := to_integer(unsigned(sw2));
      else
        lim := to_integer(unsigned(sw1));
      end if;
      if k < lim then expv := k; else expv := lim; end if;
      got := to_integer(unsigned(bcd2)) * 10 + to_integer(unsigned(bcd1));
      if got /= expv then
        errs := errs + 1;
        report "display shows " & integer'image(got) & " expected " & integer'image(expv) &
               " in " & cur severity error;
      end if;
      mon_err <= errs;
    end loop;
    wait;
  end process;

  stim : process
    procedure seconds (x : real) is
    begin
      wait for integer(x * real(SEC)) * CLK_P;
    end procedure;

    procedure type_char (c : character) is              -- PC keyboard -> RxD, 8N1
      variable b : std_logic_vector(7 downto 0);
    begin
      b := std_logic_vector(to_unsigned(character'pos(c), 8));
      report "terminal: typing '" & c & "'";
      rxd <= '0'; wait for BITP * CLK_P;
      for i in 0 to 7 loop rxd <= b(i); wait for BITP * CLK_P; end loop;
      rxd <= '1'; wait for BITP * CLK_P;
    end procedure;
  begin
    greset <= '0';
    wait for 100 ns;
    wait until falling_edge(clk);
    greset <= '1';

    seconds(4.0);
    report "car arrives on the side street";
    sscs <= '1'; seconds(1.5); sscs <= '0';
    seconds(8.5);                                      -- full cycle back to Mg_Sr
    type_char('x');
    seconds(3.0);
    report "car arrives on the side street";
    sscs <= '1'; seconds(1.5); sscs <= '0';
    seconds(8.5);
    type_char('z');
    seconds(2.5);

    if nrx = NMSG and rx_err = 0 and mon_err = 0 then
      report "*** tb_system PASSED: " & integer'image(nrx) & " debug messages, display counter correct ***";
    else
      report "*** tb_system FAILED: " & integer'image(nrx) & "/" & integer'image(NMSG) &
             " messages, " & integer'image(rx_err) & " terminal errors, " &
             integer'image(mon_err) & " display errors ***" severity error;
    end if;
    done <= true;
    wait;
  end process;
end sim;
