find_package(Qt5QuickCompiler)
if(Qt5QuickCompiler_FOUND)
	qtquick_compiler_add_resources(RESOURCES resources.qrc)
else()
	qt5_add_resources(RESOURCES resources.qrc)
endif()

add_library(bolide-calendar main.cpp ${RESOURCES})
set_target_properties(bolide-calendar PROPERTIES PREFIX "")

target_link_libraries(bolide-calendar PUBLIC
	AsteroidApp)

install(TARGETS bolide-calendar
	DESTINATION ${CMAKE_INSTALL_LIBDIR})
