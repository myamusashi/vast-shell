vast_module(vast-imagecache
    URI Vast.ImageCache
    SOURCES
        ImageCache.hpp
        ImageCache.cpp
        ImageCacheIndex.hpp
        ImageCacheIndex.cpp
    LIBRARIES
        Qt::Gui
        Qt::Network
        Qt::Quick
        vast-jobs
)
