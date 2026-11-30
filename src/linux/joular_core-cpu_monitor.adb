--
--  Copyright (c) 2026, Adel Noureddine.
--  All rights reserved. This program and the accompanying materials
--  are made available under the terms of the
--  GNU Lesser General Public License v3.0 only (LGPL-3.0-only)
--  which accompanies this distribution, and is available at:
--  https://www.gnu.org/licenses/lgpl-3.0.en.html
--
--  Author : Adel Noureddine
--

with Joular_Core.Jetson;
with Joular_Core.RAPL_Powercap;
with Joular_Core.RPI;

-- Linux: RAPL through powercap (Intel and AMD), the rails of Nvidia Jetson modules, otherwise the power models of Raspberry Pi and other boards
package body Joular_Core.CPU_Monitor is

    -- Not "Jetson", which would hide the package of that name
    type Driver_Kind is (None, RAPL, Jetson_Rails, Board_Model);

    Driver : Driver_Kind := None;

    --------------------------------------------------

    function Open return Boolean is
    begin
        -- RAPL first, the common case
        if RAPL_Powercap.Open then
            Driver := RAPL;
        -- A measured rail before a model
        elsif Jetson.Open (CPU) then
            Driver := Jetson_Rails;
        elsif RPI.Open then
            Driver := Board_Model;

        else
            Driver := None;
        end if;

        return Driver /= None;
    end Open;

    --------------------------------------------------

    function Read return Measurement is
    begin
        case Driver is
            when RAPL =>
                return (Available => True, Value => RAPL_Powercap.Get_Energy, Unit => Energy);

            -- The rail gives its power when read, it has no energy counter
            when Jetson_Rails =>
                return (Available => True, Value => Jetson.Get_Power (CPU), Unit => Power);

            -- Board models give the average power since the last reading, not energy
            when Board_Model =>
                return (Available => True, Value => RPI.Get_Power, Unit => Power);

            when None =>
                return (others => <>);
        end case;
    end Read;

    --------------------------------------------------

    procedure Close is
    begin
        case Driver is
            when RAPL => RAPL_Powercap.Close;
            when Jetson_Rails => Jetson.Close (CPU);
            when Board_Model => RPI.Close;
            when None => null;
        end case;

        Driver := None;
    end Close;

end Joular_Core.CPU_Monitor;
