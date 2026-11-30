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

-- CPU and GPU power of Nvidia Jetson modules (JetPack 5 and later), from the INA3221 sensors of the module, through hwmon sysfs
-- A source is the power of the rail feeding it when read, as the sensor averages it (the system sets over how long)
-- Where the CPU shares its rail with the GPU (e.g. Orin NX), the rail is the CPU, and the GPU has none
private package Joular_Core.Jetson is

    -- Finds the rails of the source, False when there is none or they cannot be read (JetPack 5 needs root)
    function Open (Item : in Source) return Boolean;

    -- Power drawn by the rails of the source, in watts; a rail that cannot be read counts zero
    function Get_Power (Item : in Source) return Long_Float;

    -- Forgets the rails of the source, nothing to release
    procedure Close (Item : in Source);

end Joular_Core.Jetson;
