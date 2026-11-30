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

with Ada.Strings; use Ada.Strings;
with Ada.Strings.Fixed; use Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

with Joular_Core.File_Utils; use Joular_Core.File_Utils;

package body Joular_Core.Jetson is

    Hwmon_Path : constant String := "/sys/class/hwmon";

    Driver_Name : constant String := "ina3221";

    -- soc0 is still there in a container, which hides the device tree
    Family_File : constant String := "/sys/devices/soc0/family";
    Compatible_File : constant String := "/proc/device-tree/compatible";

    Max_Sensors : constant := 64;

    -- Two INA3221 of three channels, the most a module carries
    Max_Rails : constant := 6;

    -- Bus voltage in millivolts, current in milliamps
    type Rail_Files is
       record
           Voltage : Unbounded_String;
           Current : Unbounded_String;
       end record;

    type Rail_List is array (1 .. Max_Rails) of Rail_Files;

    -- Kept per source, so closing one leaves the other
    Rails : array (Source) of Rail_List;
    Count : array (Source) of Natural := (others => 0);

    --------------------------------------------------

    -- Exact labels from the device trees of the modules: an unknown module is not available rather than guessed
    function Is_Rail_Of (Item : in Source; Label : in String) return Boolean is
    begin
        case Item is
            when CPU =>
                return Label in "CPU"                 -- AGX Xavier
                              | "VDD_CPU_GPU_CV"      -- Xavier NX, Orin NX, Orin Nano: shared with the GPU
                              | "VDD_CPU_CV"          -- AGX Orin
                              | "VDD_CPU_SOC_MSS";    -- Thor
            when GPU =>
                return Label in "GPU"                 -- AGX Xavier
                              | "VDD_GPU_SOC"         -- AGX Orin
                              | "VDD_GPU";            -- Thor
        end case;
    end Is_Rail_Of;

    --------------------------------------------------

    -- So that an INA3221 on another board is never taken for a Jetson rail
    function Is_Tegra return Boolean is
    begin
        return Index (Read_First_Line (Family_File), "Tegra") = 1
          or else Index (Read_First_Line (Compatible_File), "nvidia,tegra") > 0;
    end Is_Tegra;

    --------------------------------------------------

    -- A read can fail once and work the next time (EAGAIN), which must not lose a rail for the whole session
    function Read_Twice (File_Name : in String) return String is
        First : constant String := Read_First_Line (File_Name);
    begin
        return (if First /= "" then First else Read_First_Line (File_Name));
    end Read_Twice;

    --------------------------------------------------

    -- Keeps the channel of the sensor in Folder when it is a rail of Item that can be read
    procedure Add_Rail (Item : in Source; Folder : in String; Channel : in Character) is
        Voltage_File : constant String := Folder & "/in" & Channel & "_input";
        Current_File : constant String := Folder & "/curr" & Channel & "_input";
    begin
        -- A disabled channel has no label; an idle rail can read 0, so only a failed read rules it out
        if Count (Item) < Max_Rails
           and then Is_Rail_Of (Item, Read_Twice (Folder & "/in" & Channel & "_label"))
           and then Read_Twice (Voltage_File) /= ""
           and then Read_Twice (Current_File) /= ""
        then
            Count (Item) := Count (Item) + 1;
            Rails (Item) (Count (Item)) := (Voltage => To_Unbounded_String (Voltage_File),
                                            Current => To_Unbounded_String (Current_File));
        end if;
    end Add_Rail;

    --------------------------------------------------

    function Open (Item : in Source) return Boolean is
    begin
        Count (Item) := 0;

        if not Is_Tegra then
            return False;
        end if;

        for Number in 0 .. Max_Sensors - 1 loop
            declare
                Folder : constant String := Hwmon_Path & "/hwmon" & Trim (Natural'Image (Number), Left);
            begin
                -- Channels 1 to 3 are the rails, the ones above are shunt voltages and their sum
                if Read_First_Line (Folder & "/name") = Driver_Name then
                    for Channel in Character range '1' .. '3' loop
                        Add_Rail (Item, Folder, Channel);
                    end loop;
                end if;
            end;
        end loop;

        return Count (Item) > 0;
    end Open;

    --------------------------------------------------

    function Get_Power (Item : in Source) return Long_Float is
        Watts : Long_Float := 0.0;
    begin
        for Rail of Rails (Item) (1 .. Count (Item)) loop
            declare
                -- A failed read gives 0, so the rail counts zero; Long_Float cannot overflow here
                Millivolts : constant Long_Float := Long_Float (Read_Integer (To_String (Rail.Voltage)));
                Milliamps : constant Long_Float := Long_Float (Read_Integer (To_String (Rail.Current)));
            begin
                -- An idle rail can read a little below zero, which is no power
                Watts := Watts + Long_Float'Max (0.0, Millivolts) * Long_Float'Max (0.0, Milliamps) / 1_000_000.0;
            end;
        end loop;

        return Watts;
    end Get_Power;

    --------------------------------------------------

    procedure Close (Item : in Source) is
    begin
        Count (Item) := 0;
    end Close;

end Joular_Core.Jetson;
