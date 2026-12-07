cmake_minimum_required(VERSION 3.25)

# NeMoDev: a headless core (CK runtime, document, model, commands)
# and a Dear ImGui SDL3/GPU front end. Core tests link the core; UI tests
# build the editor itself with Dear ImGui Test Engine.
#
# Includes are written from this directory: "core/document/Document.h",
# "ui/app/EditorApp.h". tests/CheckLayering.cmake (CTest VirtoolsDevLayering)
# checks that, and that core includes no ui or ImGui header and only core
# includes a core/*/detail header.
project(NeMoDev LANGUAGES C CXX)

if(MSVC)
    set(CMAKE_INSTALL_SYSTEM_RUNTIME_DESTINATION Bin)
    set(CMAKE_INSTALL_SYSTEM_RUNTIME_COMPONENT Runtime)
    include(InstallRequiredSystemLibraries)
endif()

set_property(GLOBAL PROPERTY USE_FOLDERS ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS TRUE)
set(CMAKE_BUILD_RPATH_USE_ORIGIN TRUE)
if(APPLE)
    set(CMAKE_BUILD_RPATH "@loader_path")
    set(CMAKE_INSTALL_RPATH "@loader_path")
elseif(UNIX)
    set(CMAKE_BUILD_RPATH "$ORIGIN")
    set(CMAKE_INSTALL_RPATH "$ORIGIN")
endif()
if (NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE "Release" CACHE STRING "Choose the build type (Debug/Release)" FORCE)
endif ()

set(VIRTOOLSDEV_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}")
# Images, interface data and fonts are included; optional help is supplied locally.
set(VIRTOOLSDEV_RESOURCES_DIR "${CMAKE_CURRENT_SOURCE_DIR}/resources" CACHE PATH
        "Virtools resources: images.txt, images/, data/ and fonts/")
get_filename_component(VIRTOOLSDEV_RESOURCES_DIR "${VIRTOOLSDEV_RESOURCES_DIR}" ABSOLUTE)
foreach(_resource images.txt data/interface.nmo)
    if(NOT EXISTS "${VIRTOOLSDEV_RESOURCES_DIR}/${_resource}")
        message(FATAL_ERROR "Missing local resource: ${VIRTOOLSDEV_RESOURCES_DIR}/${_resource}. "
                "Prepare resources as described in README.md, or set VIRTOOLSDEV_RESOURCES_DIR.")
    endif()
endforeach()
set(_help_archive "${VIRTOOLSDEV_RESOURCES_DIR}/data/documentation.chm")
if(NOT EXISTS "${_help_archive}")
    set(_help_archive "${CMAKE_CURRENT_SOURCE_DIR}/local-resources/data/documentation.chm")
endif()
set(VIRTOOLSDEV_HAS_HELP OFF)
if(EXISTS "${_help_archive}")
    # A locally supplied archive may itself be a symlink. Install its contents,
    # rather than retaining a link to the developer's resource directory.
    get_filename_component(_help_archive "${_help_archive}" REALPATH)
    set(VIRTOOLSDEV_HAS_HELP ON)
else()
    message(STATUS "CHM documentation not found; local help will not be deployed.")
endif()
# SDK libraries share runtime/Bin for every configuration. The editor and its
# tests use the same directory, or a development application bundle on macOS.
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${PROJECT_BINARY_DIR}/runtime/Bin")
foreach(_configuration DEBUG RELEASE RELWITHDEBINFO MINSIZEREL)
    set(CMAKE_RUNTIME_OUTPUT_DIRECTORY_${_configuration} "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}")
endforeach()
include(cmake/NeMo2.cmake)
set(_runtime_data "${PROJECT_BINARY_DIR}/runtime/data")
if(APPLE)
    # Cocoa/SDL resolves resources relative to the development application too.
    # Share the runtime's data directory rather than maintaining another copy.
    set(_development_bundle "${PROJECT_BINARY_DIR}/runtime/NeMoDev.app/Contents")
    file(MAKE_DIRECTORY "${_development_bundle}/Resources" "${_runtime_data}")
    file(CREATE_LINK "../../../data" "${_development_bundle}/Resources/data" SYMBOLIC)
    # VxMath looks for Fonts in the bundle's resource directory.
    file(CREATE_LINK "data/fonts" "${_development_bundle}/Resources/Fonts" SYMBOLIC)
    configure_file("${CMAKE_CURRENT_SOURCE_DIR}/cmake/DevelopmentBundleInfo.plist.in"
        "${_development_bundle}/Info.plist" @ONLY)
    set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${_development_bundle}/MacOS")
    foreach(_configuration DEBUG RELEASE RELWITHDEBINFO MINSIZEREL)
        set(CMAKE_RUNTIME_OUTPUT_DIRECTORY_${_configuration} "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}")
    endforeach()
    list(APPEND CMAKE_BUILD_RPATH "@loader_path/../../../Bin")
endif()
include(cmake/ThirdPartyNotices.cmake)

option(VIRTOOLSDEV_BUILD_TESTS "Build NeMoDev tests" OFF)
# Original regression compositions are provided locally, never redistributed.
set(VIRTOOLSDEV_SAMPLE_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/local-samples" CACHE PATH
        "The directory whose data/ holds the samples the tests open")
# Dear ImGui (submodule, docking branch) with the SDL3 and SDL GPU backends.
set(VIRTOOLSDEV_IMGUI_DIR "${CMAKE_CURRENT_SOURCE_DIR}/external/imgui")
# Dear ImGui Test Engine (submodule; its own license, imgui_test_engine/LICENSE.txt):
# VirtoolsDevUiTests.exe, the editor driven through its UI (tests/ui).
set(VIRTOOLSDEV_IMGUI_TEST_ENGINE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/external/imgui_test_engine")
set(_ui_tests_default OFF)
if (VIRTOOLSDEV_BUILD_TESTS AND EXISTS "${VIRTOOLSDEV_IMGUI_TEST_ENGINE_DIR}/imgui_test_engine/imgui_te_engine.cpp")
    set(_ui_tests_default ON)
endif ()
option(VIRTOOLSDEV_BUILD_UI_TESTS "Build VirtoolsDevUiTests (Dear ImGui Test Engine)" ${_ui_tests_default})

if (NOT EXISTS "${VIRTOOLSDEV_IMGUI_DIR}/imgui.cpp")
    message(FATAL_ERROR "Dear ImGui not found at ${VIRTOOLSDEV_IMGUI_DIR}. "
            "From the NeMoDev repository root, run: git submodule update --init --recursive external/imgui")
endif ()
if (VIRTOOLSDEV_BUILD_UI_TESTS AND NOT EXISTS "${VIRTOOLSDEV_IMGUI_TEST_ENGINE_DIR}/imgui_test_engine/imgui_te_engine.cpp")
    message(FATAL_ERROR "Dear ImGui Test Engine not found at ${VIRTOOLSDEV_IMGUI_TEST_ENGINE_DIR} "
            "From the NeMoDev repository root, run: git submodule update --init --recursive external/imgui_test_engine; "
            "or configure with -DVIRTOOLSDEV_BUILD_UI_TESTS=OFF.")
endif ()

include(cmake/RuntimeTargets.cmake)
include(cmake/EditorModules.cmake)
if(NOT EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/external/nlohmann_json/CMakeLists.txt")
    message(FATAL_ERROR "nlohmann_json not found. From the NeMoDev repository root, run: "
            "git submodule update --init --recursive external/nlohmann_json")
endif()
add_subdirectory(external/nlohmann_json EXCLUDE_FROM_ALL)

# The images listed in images.txt are embedded in the editor. Interface data
# and optional local help are deployed in the runtime's root data directory.
find_package(Python3 3.8 REQUIRED COMPONENTS Interpreter)
execute_process(COMMAND "${Python3_EXECUTABLE}" -c "from PIL import Image; Image.Resampling.NEAREST"
    RESULT_VARIABLE _pillow_result OUTPUT_QUIET ERROR_QUIET)
if(NOT _pillow_result EQUAL 0)
    message(FATAL_ERROR "Resource compilation requires Pillow 9.1 or newer for ${Python3_EXECUTABLE}.\n"
        "Install Pillow with that interpreter's -m pip install \"Pillow>=9.1\", "
        "or set Python3_EXECUTABLE to the Python interpreter in your build virtual environment. "
        "See README.md for the platform-specific commands.")
endif()
file(GLOB_RECURSE _resource_images CONFIGURE_DEPENDS "${VIRTOOLSDEV_RESOURCES_DIR}/images/*")
set(_compiled_images "${PROJECT_BINARY_DIR}/generated/ResourceImages.cpp")
add_custom_command(OUTPUT "${_compiled_images}"
    COMMAND ${Python3_EXECUTABLE} "${CMAKE_CURRENT_SOURCE_DIR}/tools/GenerateResources.py"
        --root "${VIRTOOLSDEV_RESOURCES_DIR}" --output "${_compiled_images}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/tools/GenerateResources.py"
        "${VIRTOOLSDEV_RESOURCES_DIR}/images.txt" ${_resource_images}
    VERBATIM)
add_library(VirtoolsDevResources STATIC "${_compiled_images}")
target_include_directories(VirtoolsDevResources PUBLIC "${VIRTOOLSDEV_SOURCE_DIR}")
target_compile_features(VirtoolsDevResources PUBLIC cxx_std_17)
# As core/runtime/Resources.h names them.
set(VIRTOOLSDEV_DATA_FILES "${VIRTOOLSDEV_RESOURCES_DIR}/data/interface.nmo")
add_custom_target(VirtoolsDevData ALL
    COMMAND ${CMAKE_COMMAND} -E make_directory "${_runtime_data}"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different ${VIRTOOLSDEV_DATA_FILES} "${_runtime_data}"
    DEPENDS ${VIRTOOLSDEV_DATA_FILES}
    VERBATIM)
if(VIRTOOLSDEV_HAS_HELP)
    find_program(VIRTOOLSDEV_SEVEN_ZIP NAMES 7zz 7z 7za HINTS "C:/Program Files/7-Zip" REQUIRED)
    set(_help_output "${PROJECT_BINARY_DIR}/generated/help")
    add_custom_command(OUTPUT "${_help_output}/help.ndh" "${_help_output}/VirtoolsDevHelp.html"
        COMMAND ${Python3_EXECUTABLE} "${CMAKE_CURRENT_SOURCE_DIR}/tools/ExtractHelp.py"
            --archive "${_help_archive}"
            --seven-zip "${VIRTOOLSDEV_SEVEN_ZIP}" --output "${_help_output}"
        DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/tools/ExtractHelp.py"
            "${CMAKE_CURRENT_SOURCE_DIR}/tools/HelpContent.py" "${_help_archive}"
        VERBATIM)
    add_custom_target(VirtoolsDevHelp
        COMMAND ${CMAKE_COMMAND} -E make_directory "${_runtime_data}"
        COMMAND ${CMAKE_COMMAND} -E copy_if_different "${_help_archive}" "${_runtime_data}"
        COMMAND ${CMAKE_COMMAND} -E copy_directory "${_help_output}" "${_runtime_data}/help"
        DEPENDS "${_help_output}/help.ndh" "${_help_archive}"
        VERBATIM)
    add_dependencies(VirtoolsDevHelp VirtoolsDevData)
endif()
add_dependencies(VirtoolsDevData VirtoolsDevRuntime)
configure_file("${CMAKE_CURRENT_SOURCE_DIR}/resources/application.rc"
        "${PROJECT_BINARY_DIR}/generated/application.rc" @ONLY)
function(virtoolsdev_add_resources target)
    add_dependencies(${target} VirtoolsDevData)
    if(VIRTOOLSDEV_HAS_HELP)
        add_dependencies(${target} VirtoolsDevHelp)
    endif()
    target_link_libraries(${target} PRIVATE VirtoolsDevResources)
    if(WIN32)
        target_sources(${target} PRIVATE "${PROJECT_BINARY_DIR}/generated/application.rc")
    endif()
endfunction()
add_subdirectory(core)
add_subdirectory(application)
set(NEMODEV_HTML_BUILD_TESTS "${VIRTOOLSDEV_BUILD_TESTS}")
add_subdirectory(html)

if (VIRTOOLSDEV_BUILD_TESTS)
    enable_testing()
    add_subdirectory(tests)
endif ()

add_subdirectory(ui)
