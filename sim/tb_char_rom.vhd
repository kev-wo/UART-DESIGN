-- Exhaustive testbench for char_rom: all 4 states x 6 indices x invert = 0/1.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_char_rom is
end tb_char_rom;

architecture sim of tb_char_rom is
  signal st  : std_logic_vector(1 downto 0);
  signal idx : std_logic_vector(2 downto 0);
  signal invert : std_logic;
  signal ch  : std_logic_vector(7 downto 0);
  type msg_array is array (0 to 3) of string(1 to 5);
  -- indexed by the state code: 00 A, 01 C, 10 E, 11 D
  constant MSG  : msg_array := ("Mg_Sr", "My_Sr", "Mr_Sy", "Mr_Sg");
  constant IMSG : msg_array := ("mG_sR", "mY_sR", "mR_sY", "mR_sG");
begin
  dut : entity work.char_rom port map (st => st, idx => idx, invert => invert, ch => ch);

  stim : process
    variable expc : integer;
    variable errors : integer := 0;
    variable line_s : string(1 to 5);
  begin
    for v in 0 to 1 loop
      for s in 0 to 3 loop
        for i in 0 to 5 loop
          st <= std_logic_vector(to_unsigned(s, 2));
          idx <= std_logic_vector(to_unsigned(i, 3));
          if v = 1 then invert <= '1'; else invert <= '0'; end if;
          wait for 10 ns;
          if i = 5 then expc := 13;
          elsif v = 0 then expc := character'pos(MSG(s)(i + 1));
          else expc := character'pos(IMSG(s)(i + 1)); end if;
          if to_integer(unsigned(ch)) /= expc then
            errors := errors + 1;
            report "state " & integer'image(s) & " idx " & integer'image(i) & " inv " &
                   integer'image(v) & ": got " & integer'image(to_integer(unsigned(ch))) &
                   " expected " & integer'image(expc) severity error;
          elsif i < 5 then
            line_s(i + 1) := character'val(to_integer(unsigned(ch)));
          end if;
        end loop;
        report "state " & integer'image(s) & " invert " & integer'image(v) & ": """ & line_s & """ + CR";
      end loop;
    end loop;
    if errors = 0 then report "*** tb_char_rom PASSED (48 characters) ***";
    else report "*** tb_char_rom FAILED ***" severity error; end if;
    wait;
  end process;
end sim;
