vast_module(vast-search
    URI Vast.Search
    PCH_SET large
    SOURCES
        DirectoryWalker.hpp
        DirectoryWalker.cpp
        FileSearchModel.hpp
        FileSearchModel.cpp
        LaunchHistoryStore.hpp
        LaunchHistoryStore.cpp
        QmlTokenizer.hpp
        QmlTokenizer.cpp
        SearchEngine.hpp
        SearchEngine.cpp
        SettingsQmlScanner.hpp
        SettingsQmlScanner.cpp
        SettingsSearchIndex.hpp
        SettingsSearchIndex.cpp
        SettingsSearchModel.hpp
        SettingsSearchModel.cpp
    LIBRARIES
        Qt::Gui
        vast-jobs
        vast-core
)
