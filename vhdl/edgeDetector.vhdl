-- Adapted from the Gecko5 Education Hello World:
-- https://gecko5education.ti.bfh.ch/courses/helloWorld/vhdl.html
-- Copyright (c) 2024 Dr. T.J.H. Kluter
--
-- Permission is hereby granted, free of charge, to any person obtaining a copy
-- of this software and associated documentation files (the "Software"), to deal
-- in the Software without restriction, including without limitation the rights
-- to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
-- copies of the Software, and to permit persons to whom the Software is
-- furnished to do so, subject to the following conditions:
--
-- The above copyright notice and this permission notice shall be included in all
-- copies or substantial portions of the Software.
--
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
-- IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
-- FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
-- OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
-- SOFTWARE.

library ieee;
use ieee.std_logic_1164.all;

entity edgeDetector is
  port ( clock       : in  std_logic;
         reset       : in  std_logic;
         enable      : in  std_logic;
         inputValue  : in  std_logic;
         risingEdge  : out std_logic;
         fallingEdge : out std_logic);
end edgeDetector;

architecture hello of edgeDetector is

  signal edgeRegisters : std_logic_vector( 2 downto 0 );

begin
  risingEdge  <= not( edgeRegisters(2) ) and edgeRegisters(1);
  fallingEdge <= edgeRegisters(2) and not ( edgeRegisters(1) );
  
  makeRegs : process( clock ) is
  begin
    if (rising_edge(clock)) then
      if (reset = '1') then
        edgeRegisters <= inputValue&inputValue&inputValue;
      else
        edgeRegisters(2 downto 1) <= edgeRegisters(1 downto 0);
        if (enable = '1') then
          edgeRegisters(0) <= inputValue;
        end if;
      end if;
    end if;
  end process makeRegs;
end hello;