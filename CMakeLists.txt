cmake_minimum_required(VERSION 3.6.0)

project(bolide-calendar
	VERSION 0.1.0
	DESCRIPTION "Calendar with Up Next, List and Day modes for BolideOS / AsteroidOS")

find_package(AsteroidApp REQUIRED)

set(CMAKE_MODULE_PATH ${ASTEROID_MODULE_PATH})

include(FeatureSummary)
include(GNUInstallDirs)
include(AsteroidCMakeSettings)
include(AsteroidTranslations)

add_subdirectory(src)

configure_file(${CMAKE_CURRENT_SOURCE_DIR}/bolide-calendar.in
	${CMAKE_BINARY_DIR}/bolide-calendar
	@ONLY)

install(PROGRAMS ${CMAKE_BINARY_DIR}/bolide-calendar
	DESTINATION ${CMAKE_INSTALL_BINDIR})

build_translations(i18n)
generate_desktop(${CMAKE_SOURCE_DIR} bolide-calendar)

feature_summary(WHAT ALL FATAL_ON_MISSING_REQUIRED_PACKAGES)
