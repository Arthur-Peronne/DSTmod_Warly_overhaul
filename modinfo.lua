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
        label   = "Food memory size",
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
        label   = "Memory multiplier (1st repeat)",
        options = MULTIPLIER_OPTIONS,
        default = 0.75,
    },
    {
        name    = "multiplier_2",
        label   = "Memory multiplier (2nd repeat)",
        options = MULTIPLIER_OPTIONS,
        default = 0.50,
    },
    {
        name    = "multiplier_3",
        label   = "Memory multiplier (3rd repeat)",
        options = MULTIPLIER_OPTIONS,
        default = 0.25,
    },
    {
        name    = "multiplier_4",
        label   = "Memory multiplier (4th repeat)",
        options = MULTIPLIER_OPTIONS,
        default = 0.00,
    },
    {
    name    = "show_hud",
    label   = "Food memory HUD",
    client  = true,
    options = {
        {description = "ON",  data = true},
        {description = "OFF", data = false},
    },
    default = true,
    },
    {
    name    = "hud_y_offset",
    label   = "Food memory HUD position",
    client  = true,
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
    {
    name    = "buff_duration",
    label   = "Warly dish effect duration",
    hover   = "Duration of exclusive dish effects when eaten by Warly (1 day for other characters)",
    options = {
        {description = "x1.0 (1 day)",    data = 1.0},
        {description = "x1.5 (1.5 days)", data = 1.5},
        {description = "x2.0 (2 days)",   data = 2.0},
    },
    default = 1.5,
    },
    {
    name    = "universal_dishes",
    label   = "Warly dishes for everyone",
    hover   = "Wigfrid and Wurt can eat all of Warly's exclusive dishes",
    options = {
        {description = "ON",  data = true},
        {description = "OFF", data = false},
    },
    default = false,
    },
    {
    name    = "start_with_pouch",
    label   = "Start with the Chef Pouch",
    hover   = "Warly starts the game with a Chef Pouch equipped",
    options = {
        {description = "ON",  data = true},
        {description = "OFF", data = false},
    },
    default = false,
    },
    {
    name    = "duplication_max_cooks",
    label   = "Dish duplication",
    hover   = "Number of times Warly must cook a dish to reach the best chances of getting extra portions",
    options = {
        {description = "Very fast (10)",     data = 10},
        {description = "Fast (20)",          data = 20},
        {description = "Default (50)",       data = 50},
        {description = "Slow (100)",         data = 100},
        {description = "OFF",                data = false},
    },
    default = 50,
    },
}
