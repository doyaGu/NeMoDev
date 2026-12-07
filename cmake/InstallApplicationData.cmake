# Older SDKs install fonts in Bin/data. Both the development runtime and the
# installed application keep read-only data next to Bin. Run before installing
# current application data so a reinstall cannot replace it with an older copy.
set(_installation "$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}")
set(_legacy_data "${_installation}/Bin/data")
set(_data "${_installation}/data")

function(_nemodev_move_data source destination)
    file(MAKE_DIRECTORY "${destination}")
    # The installation directory is a literal path, not a glob expression.
    string(REPLACE "[" "[[]" _pattern "${source}")
    string(REPLACE "*" "[*]" _pattern "${_pattern}")
    string(REPLACE "?" "[?]" _pattern "${_pattern}")
    file(GLOB _entries LIST_DIRECTORIES true "${_pattern}/*" "${_pattern}/.*")
    foreach(_entry IN LISTS _entries)
        get_filename_component(_name "${_entry}" NAME)
        if(_name STREQUAL "." OR _name STREQUAL "..")
            continue()
        endif()
        set(_target "${destination}/${_name}")
        if(IS_DIRECTORY "${_entry}" AND NOT IS_SYMLINK "${_entry}" AND EXISTS "${_target}")
            if(NOT IS_DIRECTORY "${_target}" OR IS_SYMLINK "${_target}")
                message(FATAL_ERROR "Cannot merge application data into ${_target}")
            endif()
            _nemodev_move_data("${_entry}" "${_target}")
        else()
            file(RENAME "${_entry}" "${_target}")
        endif()
    endforeach()
    # All entries have been moved. Neither source nor destination is traversed
    # through a symlink, and both directories were checked against the prefix.
    file(REMOVE_RECURSE "${source}")
endfunction()
if(IS_DIRECTORY "${_legacy_data}")
    file(REAL_PATH "${_installation}" _prefix)
    file(REAL_PATH "${_legacy_data}" _source)
    cmake_path(IS_PREFIX _prefix "${_source}" NORMALIZE _source_inside)
    if(NOT _source_inside OR IS_SYMLINK "${_legacy_data}")
        message(FATAL_ERROR "Legacy application data must stay inside the installation: ${_legacy_data}")
    endif()
    if(EXISTS "${_data}")
        file(REAL_PATH "${_data}" _destination)
        cmake_path(IS_PREFIX _prefix "${_destination}" NORMALIZE _destination_inside)
        cmake_path(IS_PREFIX _source "${_destination}" NORMALIZE _destination_in_source)
        cmake_path(IS_PREFIX _destination "${_source}" NORMALIZE _source_in_destination)
        if(NOT _destination_inside OR _destination_in_source OR _source_in_destination)
            message(FATAL_ERROR "Application data directories must not overlap or leave the installation")
        endif()
        _nemodev_move_data("${_legacy_data}" "${_data}")
    else()
        file(RENAME "${_legacy_data}" "${_data}")
    endif()
endif()

# Current VxMath installs these fonts in Fonts and searches there at runtime.
# Also deploy the editor's copies beside its other read-only application data.
set(_sdk_fonts "${_installation}/Fonts")
if(IS_DIRECTORY "${_sdk_fonts}")
    if(IS_SYMLINK "${_data}" OR IS_SYMLINK "${_data}/fonts")
        message(FATAL_ERROR "Editor fonts must stay inside the installation: ${_data}/fonts")
    endif()
    file(COPY
        "${_sdk_fonts}/NotoSans-Regular.ttf"
        "${_sdk_fonts}/NotoSans-Bold.ttf"
        "${_sdk_fonts}/NotoSansSC-Regular.otf"
        "${_sdk_fonts}/OFL-NotoSans.txt"
        "${_sdk_fonts}/OFL.txt"
        DESTINATION "${_data}/fonts")
endif()
