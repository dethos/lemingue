cmake_minimum_required(VERSION 3.5)
project(lemingue C CXX)

# Clickable builds with CMAKE_INSTALL_PREFIX=/ and DESTDIR set to the click
# staging directory, so everything below lands at the package root.
set(PROJECT_NAME "lemingue")

configure_file(manifest.json.in ${CMAKE_CURRENT_BINARY_DIR}/manifest.json)

install(FILES ${CMAKE_CURRENT_BINARY_DIR}/manifest.json DESTINATION /)
install(FILES ${PROJECT_NAME}.apparmor DESTINATION /)
install(FILES ${PROJECT_NAME}.desktop DESTINATION /)
install(DIRECTORY qml DESTINATION /)
install(FILES assets/logo.svg assets/messages-unread.svg DESTINATION /assets)
