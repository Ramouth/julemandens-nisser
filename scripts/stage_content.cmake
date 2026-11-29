# Stage the shared assets and data into the Godot project, without changing the
# originals: assets/textures -> godot/content/textures, data/maps/*.json ->
# godot/content/maps, the definitions below -> godot/content/data.
#   cmake -P scripts/stage_content.cmake
# The same on Linux, macOS and Windows. A file is copied only when its content
# differs from the staged copy, so an unchanged file keeps its time and Godot does
# not reimport it. -DUMM_ROOT=<repo> and -DCONTENT_DIR=<folder> (given before -P)
# override the defaults.
cmake_minimum_required(VERSION 3.22)
if(NOT DEFINED UMM_ROOT)
    get_filename_component(UMM_ROOT "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
endif()
if(NOT DEFINED CONTENT_DIR)
    set(CONTENT_DIR "${UMM_ROOT}/godot/content")
endif()

function(stage from to)   # stage <source file> <destination file>
    get_filename_component(folder "${to}" DIRECTORY)
    file(MAKE_DIRECTORY "${folder}")
    file(COPY_FILE "${from}" "${to}" ONLY_IF_DIFFERENT)
endfunction()

file(MAKE_DIRECTORY "${CONTENT_DIR}/textures" "${CONTENT_DIR}/maps" "${CONTENT_DIR}/data")
file(GLOB_RECURSE textures RELATIVE "${UMM_ROOT}/assets/textures" "${UMM_ROOT}/assets/textures/*")
foreach(texture IN LISTS textures)
    stage("${UMM_ROOT}/assets/textures/${texture}" "${CONTENT_DIR}/textures/${texture}")
endforeach()
file(GLOB maps RELATIVE "${UMM_ROOT}/data/maps" "${UMM_ROOT}/data/maps/*.json")
if(NOT maps)
    message(FATAL_ERROR "No maps in ${UMM_ROOT}/data/maps")
endif()
foreach(map IN LISTS maps)
    stage("${UMM_ROOT}/data/maps/${map}" "${CONTENT_DIR}/maps/${map}")
endforeach()
foreach(definition units spells buildings items hero_tree campaign combat_tips combat_layouts world abilities sc_classes)
    if(EXISTS "${UMM_ROOT}/data/${definition}.json")
        stage("${UMM_ROOT}/data/${definition}.json" "${CONTENT_DIR}/data/${definition}.json")
    endif()
endforeach()
