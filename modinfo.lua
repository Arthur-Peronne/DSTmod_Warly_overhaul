name = "Warly Overhaul"
description = "A complete rework of Warly: FIFO food memory, seasonings transformed into dishes, and various QoL modifications."
author = "Arthur P"
version = "0.1.0"

api_version = 10

dst_compatible = true
dont_starve_compatible = false
reign_of_giants_compatible = false

all_clients_require_mod = true
client_only_mod = false

icon_atlas = nil
icon = nil

local MULTIPLIER_OPTIONS = {
    {description = "0.00", data = 0.00},
    {description = "0.05", data = 0.05},
    {description = "0.10", data = 0.10},
    {description = "0.15", data = 0.15},
    {description = "0.20", data = 0.20},
    {description = "0.25", data = 0.25},
    {description = "0.30", data = 0.30},
    {description = "0.35", data = 0.35},
    {description = "0.40", data = 0.40},
    {description = "0.45", data = 0.45},
    {description = "0.50", data = 0.50},
    {description = "0.55", data = 0.55},
    {description = "0.60", data = 0.60},
    {description = "0.65", data = 0.65},
    {description = "0.70", data = 0.70},
    {description = "0.75", data = 0.75},
    {description = "0.80", data = 0.80},
    {description = "0.85", data = 0.85},
    {description = "0.90", data = 0.90},
    {description = "0.95", data = 0.95},
    {description = "1.00", data = 1.00},
}

configuration_options = {
    {
        name    = "memory_size",
        label   = "Food Memory Size",
        options = {
            {description = "Default (2/3/4)", data = "default"},
            {description = "Fixed: 2",        data = 2},
            {description = "Fixed: 3",        data = 3},
            {description = "Fixed: 4",        data = 4},
        },
        default = "default",
    },
    {
        name    = "multiplier_1",
        label   = "Memory Multiplier (1st repeat)",
        options = MULTIPLIER_OPTIONS,
        default = 0.75,
    },
    {
        name    = "multiplier_2",
        label   = "Memory Multiplier (2nd repeat)",
        options = MULTIPLIER_OPTIONS,
        default = 0.50,
    },
    {
        name    = "multiplier_3",
        label   = "Memory Multiplier (3rd repeat)",
        options = MULTIPLIER_OPTIONS,
        default = 0.25,
    },
    {
        name    = "multiplier_4",
        label   = "Memory Multiplier (4th repeat)",
        options = MULTIPLIER_OPTIONS,
        default = 0.00,
    },
    {
    name    = "show_hud",
    label   = "Food Memory HUD",
    options = {
        {description = "ON",  data = true},
        {description = "OFF", data = false},
    },
    default = true,
    },
    {
        name    = "hud_y_offset",
        label   = "Food Memory HUD position",
        options = {
            {description = "Very high (80)",    data = 80},
            {description = "High (100)",        data = 100},
            {description = "Default (116)",     data = 116},
            {description = "Low (140)",         data = 140},
            {description = "Very low (160)",    data = 160},
            {description = "Lowest (200)",      data = 200},
        },
        default = 116,
    },
}
