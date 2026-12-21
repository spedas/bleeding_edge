spd_geopack readme

This folder contains an IDL native implementation of the GEOPACK DLM functions. It was created with the help of AI.

Sub-directories:

1. geopack_files

This directory contains the main GEOPACK functions. All functions have the same name as the DLM but with an extra spd_ prefix. For example, the DLM function geopack_recalc is spd_geopack_recalc. The model coefficients are included in geopack_files/helper_functions/coef.

2. geopack_external

This contains the same files as the SPEDAS directory external/IDL_GEOPACK but now they call functions in spd_geopack and not in the DLM.

3. examples

These files are implementations of some of the cribs in the rest of SPEDAS that use GEOPACK functions.

4. validation

These files are tests of the native implementation. validation/dlm compares its results to the GEOPACK DLM, and validation/speed compares its speed to the DLM.
Run spd_geopack_test_calendar from validation/ to check calendar and clock handling offline without the GEOPACK DLM.

Calendar and clock inputs

Use integer-valued years, months, days and days of year. Fractional dates give the fill value -1d31 for the affected rows in spd_geopack_epoch with /COMPUTE_EPOCH. They raise an error before spd_geopack_recalc or spd_geopack_recalc_08 changes the saved state.

Hours, minutes and seconds may be fractional. For example, 12.5 hours means 12:30 UTC. RECALC and RECALC_08 carry times across midnight. EPOCH requires each clock component to be in range and their sum to be within the day. It adds the components before truncating to whole milliseconds, so 30.5 seconds is equivalent to 30 seconds and 500 milliseconds.

Coefficient files:

The native code needs no setup for TA16; its coefficients are included in coef.

TS07 needs two types of coefficients:
- Static tail tables (TAIL_PAR), the same for all times. These are included in coef.
- A dynamic coefficient file for the time of interest. This is not included and not downloaded automatically. The NASA SPDF archive has fits every five minutes for 1995-2016, in yearly .tgz files:
  https://spdf.gsfc.nasa.gov/pub/data/aaa_special-purpose-datasets/empirical-magnetic-field-modeling-database-with-TS07D-coefficients/derived_products/ts07_coefficients/
  Load the file with spd_geopack_ts07_loadcoef, or pass it as ts07_param_file to spd_ts07. A sample file for testing, ts07_sample_dyncoef.par, is in https://themis.ssl.berkeley.edu/data/themis/spedas/geopack/tailpar/

The DLM needs the directories of its TA16 and TS07 files, set with the environment variables GEOPACK_TA16_PATH and GEOPACK_TS07_PATH (or geopack_ta16_setpath and geopack_ts07_setpath). 
