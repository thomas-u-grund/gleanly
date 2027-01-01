## Submission

This is a new submission.

## Test environments

* macOS 26.5 (aarch64), R 4.6.0
* win-builder (x86_64 Windows Server 2022), R-devel (2026-12-27 r91164)
* GitHub Actions: Ubuntu, Windows and macOS, R release

## R CMD check results

There were no errors. Notes:

* "New submission".
* "File which contains pragma(s) suppressing diagnostics: src/include/json.hpp". This is the bundled header-only
  library 'JSON for Modern C++' (MIT), whose authors are listed in Authors@R. The pragmas that switch off the
  float-equal warning were removed.

## Notes for the reviewer

* Examples that need a network connection, and in some cases an account, are inside `if (interactive())`. The other
  examples and all tests run offline.
* The package writes only to the session's temporary directory, to folders and files the user names, and to
  `tools::R_user_dir("gleanly", ...)` (a keys file made when the user calls `gly_keys()`, and a catalog of about 6 MB
  that is replaced once a week).
