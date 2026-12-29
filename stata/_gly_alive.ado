*! version 1.0.0  29dec2026  _gly_alive: one line that says gleanly is still at work, and for how long
program define _gly_alive
    version 17.0
    args platform what
    local s ""
    if "$GLY_T0" != "" {
        local s = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - $GLY_T0) / 1000)
        local s " (`s' s so far)"
    }
    noisily display as text "  gleanly `platform': `what'`s'"
end
