qt_add_library(vast-jobs SHARED
    JobExecutor.hpp
    JobExecutor.cpp
)

vast_pch(vast-jobs)
target_link_libraries(vast-jobs PUBLIC Qt::Core)

set_property(TARGET vast-jobs APPEND PROPERTY INSTALL_RPATH "$ORIGIN")
install(TARGETS vast-jobs
    LIBRARY DESTINATION "${INSTALL_QMLDIR}/Vast/lib"
    RUNTIME DESTINATION "${INSTALL_QMLDIR}/Vast/lib"
)
