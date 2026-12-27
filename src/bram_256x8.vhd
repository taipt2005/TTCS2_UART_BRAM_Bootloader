library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity bram_256x8 is
    port (
        clk  : in  std_logic;
        we   : in  std_logic;
        addr : in  unsigned(7 downto 0);
        din  : in  std_logic_vector(7 downto 0);
        dout : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of bram_256x8 is
    type ram_t is array (0 to 255) of std_logic_vector(7 downto 0);
    signal ram      : ram_t := (others => (others => '0'));
    signal dout_reg : std_logic_vector(7 downto 0) := (others => '0');

    -- Encourage Vivado to infer block RAM for this memory.
    attribute ram_style : string;
    attribute ram_style of ram : signal is "block";
begin
    dout <= dout_reg;

    -- Single-port synchronous RAM:
    -- write when WE=1; otherwise perform a synchronous read.
    process (clk)
    begin
        if rising_edge(clk) then
            if we = '1' then
                ram(to_integer(addr)) <= din;
            else
                dout_reg <= ram(to_integer(addr));
            end if;
        end if;
    end process;
end architecture;
