# The pdfium that the Linux and Windows builds ship, pinned and hash-checked.
#
# Why (audit finding platform-5): the `printing` plugin downloads a prebuilt
# pdfium from bblanchon/pdfium-binaries while CMake configures the app. On Linux
# it does so with no hash, and on Windows it runs the PDFiumConfig.cmake inside
# the archive. Its PRINTING_PDFIUM_DIR option names an existing pdfium to use
# instead, so the plugin never downloads one here:
#
#   compendium_pin_pdfium(os)     runs BEFORE the plugins are added. It downloads
#                                 the pinned release's archive with
#                                 file(DOWNLOAD EXPECTED_HASH ... TLS_VERIFY ON),
#                                 stops the configure step unless it matches the
#                                 pin, extracts it, checks the library inside,
#                                 and forces PRINTING_PDFIUM_DIR to that
#                                 directory. Nothing in the archive runs before
#                                 its hash has matched.
#   compendium_verify_pdfium(os)  runs straight AFTER. It stops the configure step
#                                 if the plugin downloaded a pdfium of its own,
#                                 and checks the name and SHA-256 of the library
#                                 the plugin hands Flutter to bundle.
#
# app/linux/CMakeLists.txt and app/windows/CMakeLists.txt call both. The
# release tooling reads the set(...) lines below (tools/release/pdfium_pin.py)
# for the SBOM; tools/release/test_pdfium_pin.py guards the wiring and runs both
# functions against fakes.
#
# Version: chromium/5200 (PDFium 106.0.5200.0, released 2022-07-25) is the
# release printing 6.0.0 asks for by default, so pinning it changes nothing the
# app does. Moving to a newer pdfium-binaries release is a separate change: the
# printing plugin's C++ is written against this release's API and archive
# layout, and it must be tested on Windows.
#
# Hashes: computed (sha256sum) from the release assets downloaded on
# 2026-10-06; the linux-x64 archive also matched an earlier, independent
# download by a previous build. pdfium-binaries publishes no checksums for
# chromium/5200 (the release page lists none, and the release predates
# GitHub's per-asset digests). The LIBRARY hashes are of lib/libpdfium.so and
# bin/pdfium.dll inside those archives.
#
# Changing any of this (a printing upgrade or a new pdfium release):
#   1. read the new plugin's linux/ and windows/CMakeLists.txt: this file
#      relies on PRINTING_PDFIUM_DIR replacing the download, on
#      printing_bundled_libraries naming what ships, and on download_project
#      working in <build>/pdfium-download;
#   2. download each pdfium-<os>-<arch>.tgz and record both hashes per target
#      (the x64 pdfium.dll must be unsigned, with a header checksum of 0 and
#      a size that is a multiple of 8, or the SBOM step of a signed release
#      fails);
#   3. replace app/assets/licenses/pdfium-LICENSE.txt with that release's
#      LICENSE and update COMPENDIUM_PDFIUM_LICENSE_SHA256 (see below);
#   4. run python3 tools/release/test_pdfium_pin.py.
# docs/dev/releasing.md ("Pinned native dependencies") has the commands.

# The printing plugin version this file was written against (pubspec.lock).
set(COMPENDIUM_PDFIUM_PRINTING_VERSION "6.0.0")

# bblanchon/pdfium-binaries release tag chromium/<this>.
set(COMPENDIUM_PDFIUM_VERSION "5200")
set(COMPENDIUM_PDFIUM_FULL_VERSION "106.0.5200.0")

# The name the plugin ships the library under, next to itself in the bundle. The
# SBOM names this file, and compendium_verify_pdfium fails if it changes.
set(COMPENDIUM_PDFIUM_SHIPPED_NAME_linux "libpdfium_printing.so")
set(COMPENDIUM_PDFIUM_SHIPPED_NAME_win "pdfium_printing.dll")

# SHA-256 of pdfium-<os>-<arch>.tgz, and of the library inside it.
set(COMPENDIUM_PDFIUM_ARCHIVE_SHA256_linux_x64 "0e68e7f0c7619a5b4a91431fad516d665cc52f0c341d701b21aad71a6c6d41d9")
set(COMPENDIUM_PDFIUM_LIBRARY_SHA256_linux_x64 "d585300f4a8ce25cfb3a290fdd16caeedf102bb89194a0d3835f27a9ca09bd24")
set(COMPENDIUM_PDFIUM_ARCHIVE_SHA256_linux_arm64 "2a888b49c5474c436da465b223fca1311cf25e542a8070df3d4096f8d6b2df4d")
set(COMPENDIUM_PDFIUM_LIBRARY_SHA256_linux_arm64 "47a642b9172e6f239a7fc454409d3cea7fb74b699d181c3390d7e65b3534ef39")
set(COMPENDIUM_PDFIUM_ARCHIVE_SHA256_win_x64 "8e900c3e5103ae9a3aa7800653e804575c687d132fcfb4deda7bb2ce04aca8d2")
set(COMPENDIUM_PDFIUM_LIBRARY_SHA256_win_x64 "0c88ebacc0393fd45fc3e7b35e31e72c9e55b633a846a7ecf4085694dba68abd")
set(COMPENDIUM_PDFIUM_ARCHIVE_SHA256_win_arm64 "0fe0eddf65e92cbc72e0d92fdd552f132c430fdb2b4ab97fed18685bc70cadd8")
set(COMPENDIUM_PDFIUM_LIBRARY_SHA256_win_arm64 "ee4827beb15312eeec4b71b91e0fe222d051d9b56aecad99146be5e3e6ddcfd1")

# SHA-256 of LICENSE in the Linux archives (the Windows archives carry the same
# text with CRLF line endings). It is UTF-8 except for one Latin-1 byte in
# FreeType's notice ("copyright \xa9 <year>"); the bundled copy,
# app/assets/licenses/pdfium-LICENSE.txt, re-encodes that one character as
# UTF-8 because the app decodes the asset strictly. Nothing else differs.
set(COMPENDIUM_PDFIUM_LICENSE_SHA256 "0f00d0bb0e8a07d499439de08e1192a88eae06b055877db098b28dc3ca0892ce")

# Where the release assets live. Only the tests point this elsewhere (a
# file:// directory).
if(NOT DEFINED COMPENDIUM_PDFIUM_URL_BASE)
  set(COMPENDIUM_PDFIUM_URL_BASE
    "https://github.com/bblanchon/pdfium-binaries/releases/download")
endif()

# Stops the configure step unless `library` is the pinned library for `key`
# (<os>_<arch>).
function(compendium_check_pdfium_library library key)
  set(expected "${COMPENDIUM_PDFIUM_LIBRARY_SHA256_${key}}")
  if(expected STREQUAL "")
    message(FATAL_ERROR
      "pdfium: no pinned library SHA-256 for ${key} in packaging/pdfium/pdfium.cmake.")
  endif()
  if(NOT EXISTS "${library}")
    message(FATAL_ERROR "pdfium: ${library} not found.")
  endif()
  file(SHA256 "${library}" actual)
  if(NOT actual STREQUAL expected)
    message(FATAL_ERROR
      "pdfium: SHA-256 mismatch for ${library}\n"
      "  expected ${expected}\n"
      "  actual   ${actual}")
  endif()
endfunction()

# os: "linux" or "win", as in the release asset names.
function(compendium_pin_pdfium os)
  if(NOT DEFINED COMPENDIUM_PDFIUM_BUILD_DIR)
    # printing's download_project works in the top-level build directory too.
    set(COMPENDIUM_PDFIUM_BUILD_DIR "${CMAKE_BINARY_DIR}")
  endif()

  # FORCE: the plugin's own set(... CACHE ...) then leaves these values alone,
  # and a stray -DPDFIUM_VERSION=latest cannot unpin the build. With
  # PRINTING_PDFIUM_DIR set (below) the plugin does not read them to download.
  set(PDFIUM_VERSION "${COMPENDIUM_PDFIUM_VERSION}" CACHE STRING
    "pdfium-binaries release used by printing (pinned by packaging/pdfium/pdfium.cmake)" FORCE)
  if(os STREQUAL "win")
    set(platform_prefix "windows-")
  else()
    set(platform_prefix "${os}-")
  endif()
  if(NOT FLUTTER_TARGET_PLATFORM MATCHES "^${platform_prefix}")
    message(FATAL_ERROR
      "pdfium: FLUTTER_TARGET_PLATFORM is '${FLUTTER_TARGET_PLATFORM}', expected ${platform_prefix}<arch>.")
  endif()
  string(REPLACE "${platform_prefix}" "" arch "${FLUTTER_TARGET_PLATFORM}")
  set(PDFIUM_ARCH "${arch}" CACHE STRING
    "pdfium architecture used by printing (pinned by packaging/pdfium/pdfium.cmake)" FORCE)

  set(target "${os}-${arch}")
  string(REPLACE "-" "_" key "${target}")
  set(expected "${COMPENDIUM_PDFIUM_ARCHIVE_SHA256_${key}}")
  if(expected STREQUAL "")
    message(FATAL_ERROR
      "pdfium: no pinned SHA-256 for pdfium-${target} in packaging/pdfium/pdfium.cmake.")
  endif()

  # Fetch and check the pinned asset BEFORE anything is extracted from it. A
  # copy that already matches is kept, so a reconfigure does not fetch again.
  set(url "${COMPENDIUM_PDFIUM_URL_BASE}/chromium/${COMPENDIUM_PDFIUM_VERSION}/pdfium-${target}.tgz")
  set(preverified "${COMPENDIUM_PDFIUM_BUILD_DIR}/pdfium-preverify/pdfium-${target}.tgz")
  set(actual "")
  if(EXISTS "${preverified}")
    file(SHA256 "${preverified}" actual)
  endif()
  if(NOT actual STREQUAL expected)
    # A hash mismatch is a fatal error inside file(DOWNLOAD) itself.
    file(DOWNLOAD "${url}" "${preverified}"
      EXPECTED_HASH SHA256=${expected}
      TLS_VERIFY ON
      STATUS status)
    list(GET status 0 code)
    if(NOT code EQUAL 0)
      list(GET status 1 reason)
      message(FATAL_ERROR "pdfium: download of ${url} failed (${code}: ${reason}).")
    endif()
    file(SHA256 "${preverified}" actual)
    if(NOT actual STREQUAL expected)
      message(FATAL_ERROR
        "pdfium: SHA-256 mismatch for ${url}\n"
        "  expected ${expected}\n"
        "  actual   ${actual}")
    endif()
  endif()
  message(STATUS "pdfium chromium/${COMPENDIUM_PDFIUM_VERSION} (${target}) pre-verified: ${actual}")

  # Extract afresh each time, so nothing altered or left from another release
  # survives. Timestamps come from the archive, so this causes no rebuild.
  set(verified_dir "${COMPENDIUM_PDFIUM_BUILD_DIR}/pdfium-verified")
  file(REMOVE_RECURSE "${verified_dir}")
  file(MAKE_DIRECTORY "${verified_dir}")
  execute_process(
    COMMAND "${CMAKE_COMMAND}" -E tar xzf "${preverified}"
    WORKING_DIRECTORY "${verified_dir}"
    RESULT_VARIABLE result)
  if(NOT result EQUAL 0)
    message(FATAL_ERROR "pdfium: extracting ${preverified} failed (${result}).")
  endif()
  if(os STREQUAL "win")
    set(library "${verified_dir}/bin/pdfium.dll")
  else()
    set(library "${verified_dir}/lib/libpdfium.so")
  endif()
  compendium_check_pdfium_library("${library}" "${key}")

  # What the plugin downloaded in this build directory before it was pointed at
  # ours. Removed so that compendium_verify_pdfium can tell a new download.
  file(REMOVE_RECURSE
    "${COMPENDIUM_PDFIUM_BUILD_DIR}/pdfium-download"
    "${COMPENDIUM_PDFIUM_BUILD_DIR}/pdfium-src")

  # FORCE: also overrides a -DPRINTING_PDFIUM_DIR, and the environment variable
  # of that name, which the plugin reads on Linux.
  set(PRINTING_PDFIUM_DIR "${verified_dir}" CACHE PATH
    "Verified pdfium used by printing (set by packaging/pdfium/pdfium.cmake)" FORCE)
endfunction()

# os: "linux" or "win", as in the release asset names.
function(compendium_verify_pdfium os)
  if(NOT DEFINED COMPENDIUM_PDFIUM_BUILD_DIR)
    # printing's download_project works in the top-level build directory too.
    set(COMPENDIUM_PDFIUM_BUILD_DIR "${CMAKE_BINARY_DIR}")
  endif()
  if(EXISTS "${COMPENDIUM_PDFIUM_BUILD_DIR}/pdfium-download")
    message(FATAL_ERROR
      "pdfium: the printing plugin downloaded its own pdfium instead of using "
      "PRINTING_PDFIUM_DIR. Call compendium_pin_pdfium(<os>) before the plugins are "
      "added, and re-check the plugin's CMakeLists.txt.")
  endif()

  # Set by the plugin for Flutter's generated_plugins.cmake, which this is
  # called straight after: the files installed next to the plugin.
  set(shipped "${COMPENDIUM_PDFIUM_SHIPPED_NAME_${os}}")
  set(library "${printing_bundled_libraries}")
  get_filename_component(name "${library}" NAME)
  list(LENGTH printing_bundled_libraries count)
  if(NOT count EQUAL 1 OR NOT name STREQUAL shipped)
    message(FATAL_ERROR
      "pdfium: the printing plugin bundles '${printing_bundled_libraries}', expected "
      "only ${shipped}; re-check the plugin's CMakeLists.txt.")
  endif()
  set(target "${os}-${PDFIUM_ARCH}")
  string(REPLACE "-" "_" key "${target}")
  compendium_check_pdfium_library("${library}" "${key}")
  message(STATUS
    "pdfium chromium/${COMPENDIUM_PDFIUM_VERSION} (${target}) verified: ${library}")
endfunction()
