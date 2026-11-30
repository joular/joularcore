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

with Joular_Core.GPU_Nvidia_NVML;
with Joular_Core.GPU_AMD_Sysfs;
with Joular_Core.Jetson;

package body Joular_Core.GPU_Monitor is

    -- All of them, so a machine carrying GPUs of several kinds is read whole
    Nvidia_Open : Boolean := False;
    Jetson_Open : Boolean := False;
    AMD_Open : Boolean := False;

    --------------------------------------------------

    function Open return Boolean is
    begin
        Nvidia_Open := GPU_Nvidia_NVML.Open;

        -- NVML gives no power for the GPU of a Jetson; if it ever does, the rail would count that GPU twice
        Jetson_Open := not Nvidia_Open and then Jetson.Open (GPU);

        AMD_Open := GPU_AMD_Sysfs.Open;

        return Nvidia_Open or Jetson_Open or AMD_Open;
    end Open;

    --------------------------------------------------

    function Read return Measurement is
        Watts : Long_Float := 0.0;
    begin
        if not (Nvidia_Open or Jetson_Open or AMD_Open) then
            return (others => <>);
        end if;

        if Nvidia_Open then
            Watts := Watts + GPU_Nvidia_NVML.Get_Power;
        end if;

        if Jetson_Open then
            Watts := Watts + Jetson.Get_Power (GPU);
        end if;

        if AMD_Open then
            Watts := Watts + GPU_AMD_Sysfs.Get_Power;
        end if;

        return (Available => True, Value => Watts, Unit => Power);
    end Read;

    --------------------------------------------------

    procedure Close is
    begin
        GPU_Nvidia_NVML.Close;
        Jetson.Close (GPU);
        GPU_AMD_Sysfs.Close;

        Nvidia_Open := False;
        Jetson_Open := False;
        AMD_Open := False;
    end Close;

end Joular_Core.GPU_Monitor;
