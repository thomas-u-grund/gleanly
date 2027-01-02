*! version 1.0.0  29dec2026  gleanly report: the details for the report form. Nothing is sent by this command.
program define _gly_report
    version 17.0
    syntax [anything(name=source)]
    display as text _n "Put these into the report form on the gleanly website (About and contact, Report a problem):"
    if `"`source'"' != "" display as text "Which source: " `"`source'"'
    display as text "gleanly 1.1.2, Stata `c(stata_version)', `c(os)' (`c(machine_type)')"
    display as text "Date: `c(current_date)'"
end
