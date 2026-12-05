cmake_minimum_required(VERSION 3.20)
project(Qt6_Monitoring_Console LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

add_compile_options(-Wall -Wextra)

find_package(Qt6 REQUIRED COMPONENTS
    Core
    Gui
    Qml
    Quick
    QuickControls2
    Multimedia
)

file(GLOB SRC_FILES CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/Src/*.cpp")
file(GLOB QML_FILES CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/Qml/*.qml")
file(GLOB ASSET_FILES CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/Assets/*")

qt_add_executable(vitalguard_console ${SRC_FILES})

qt_add_resources(vitalguard_console "qml_resources"
    PREFIX "/"
    BASE "${CMAKE_CURRENT_SOURCE_DIR}/Qml"
    FILES ${QML_FILES}
)

if(ASSET_FILES)
    qt_add_resources(vitalguard_console "asset_resources"
        PREFIX "/Assets"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}/Assets"
        FILES ${ASSET_FILES}
    )
endif()

target_include_directories(vitalguard_console PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/Inc
)

target_link_libraries(vitalguard_console PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::Multimedia
)