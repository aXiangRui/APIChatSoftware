cmake_minimum_required(VERSION 3.14)
project(writer)

# EUI-NEO 作为子项目
add_subdirectory(external/EUI-NEO)

# 写作应用（引入 EUI 入口 main）
add_executable(writer
    "${CMAKE_CURRENT_SOURCE_DIR}/external/EUI-NEO/core/app/glfw_app_main.cpp"
    src/main.cpp
)
eui_neo_configure_app(writer)
